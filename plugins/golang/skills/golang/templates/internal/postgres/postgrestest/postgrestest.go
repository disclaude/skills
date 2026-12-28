// Package postgrestest gives each test its own migrated database.
package postgrestest

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io/fs"
	"net/url"
	"os"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/stretchr/testify/require"

	"acme.example/shop/internal/postgres"
)

const (
	variable = "TEST_DATABASE_URL"
	// The project belongs into the prefix, because several may share the server.
	prefix = "shop_template_"
)

// Main builds the template once, before the tests of a package clone it.
func Main(m *testing.M) {
	if err := prepare(context.Background()); err != nil {
		fmt.Fprintln(os.Stderr, "prepare test database:", err)
		os.Exit(1)
	}
	os.Exit(m.Run())
}

// New returns the URL of a fresh database; the package has to call Main.
func New(t testing.TB) string {
	t.Helper()
	address, drop, err := clone(context.Background())
	require.NoError(t, err)
	t.Cleanup(func() { require.NoError(t, drop()) })
	return address
}

// NewAt returns the URL of an empty database that stopped at a migration, to test the one after it.
func NewAt(t testing.TB, version uint) string {
	t.Helper()
	ctx, name := context.Background(), "shop_test_"+strings.ToLower(rand.Text())
	require.NoError(t, onServer(ctx, "CREATE DATABASE "+name))
	t.Cleanup(func() { require.NoError(t, onServer(ctx, "DROP DATABASE "+name+" WITH (FORCE)")) })
	address, err := addressOf(name)
	require.NoError(t, err)
	require.NoError(t, postgres.MigrateTo(
		ctx,
		address,
		version,
	))
	return address
}

// Migrated serves programs that run outside of go test, such as cmd/jetgen.
func Migrated(ctx context.Context) (address string, drop func() error, err error) {
	if err := prepare(ctx); err != nil {
		return "", nil, err
	}
	return clone(ctx)
}

func clone(ctx context.Context) (string, func() error, error) {
	template, err := templateName()
	if err != nil {
		return "", nil, err
	}
	name := "shop_test_" + strings.ToLower(rand.Text())
	if err := onServer(ctx, "CREATE DATABASE "+name+" TEMPLATE "+template); err != nil {
		return "", nil, err
	}
	address, err := addressOf(name)
	drop := func() error {
		return onServer(context.Background(), "DROP DATABASE "+name+" WITH (FORCE)")
	}
	return address, drop, err
}

func prepare(ctx context.Context) (err error) {
	name, err := templateName()
	if err != nil {
		return err
	}
	server, err := connect(ctx)
	if err != nil {
		return err
	}
	defer func() { err = errors.Join(err, server.Close(ctx)) }()
	// go test starts the packages at once; the lock ends with the connection.
	if _, err := server.Exec(ctx, "SELECT pg_advisory_lock(hashtext('acme/shop template'))"); err != nil {
		return err
	}
	var finished bool
	if err := server.QueryRow(
		ctx,
		"SELECT EXISTS (SELECT FROM pg_database WHERE datname = $1 AND datistemplate)",
		name,
	).Scan(&finished); err != nil || finished {
		return err
	}
	return build(
		ctx,
		server,
		name,
	)
}

func build(
	ctx context.Context,
	server *pgx.Conn,
	name string,
) error {
	for _, statement := range []string{
		// Only an own build cut short: a finished template with another hash belongs to another checkout.
		"DROP DATABASE IF EXISTS " + name + " WITH (FORCE)",
		"CREATE DATABASE " + name,
	} {
		if _, err := server.Exec(ctx, statement); err != nil {
			return err
		}
	}
	address, err := addressOf(name)
	if err != nil {
		return err
	}
	if err := postgres.Migrate(ctx, address); err != nil {
		return err
	}
	// Marked last, so a build cut short shows; a clone fails while a session is open on its template.
	_, err = server.Exec(ctx, "ALTER DATABASE "+name+" WITH IS_TEMPLATE true ALLOW_CONNECTIONS false")
	return err
}

func templateName() (string, error) {
	paths, err := fs.Glob(postgres.Migrations, "migrations/*.up.sql")
	if err != nil {
		return "", err
	}
	hash := sha256.New()
	for _, path := range paths {
		content, err := postgres.Migrations.ReadFile(path)
		if err != nil {
			return "", err
		}
		hash.Write([]byte(path + "\x00" + string(content) + "\x00"))
	}
	return prefix + hex.EncodeToString(hash.Sum(nil))[:16], nil
}

func addressOf(database string) (string, error) {
	address, err := url.Parse(os.Getenv(variable))
	if err != nil {
		return "", errors.New(variable + " is not a URL")
	}
	address.Path = "/" + database
	return address.String(), nil
}

func onServer(ctx context.Context, statement string) (err error) {
	server, err := connect(ctx)
	if err != nil {
		return err
	}
	defer func() { err = errors.Join(err, server.Close(ctx)) }()
	_, err = server.Exec(ctx, statement)
	return err
}

func connect(ctx context.Context) (*pgx.Conn, error) {
	config, err := postgres.Config(os.Getenv(variable))
	if err != nil {
		return nil, fmt.Errorf("%s: %w", variable, err)
	}
	return pgx.ConnectConfig(ctx, config)
}
