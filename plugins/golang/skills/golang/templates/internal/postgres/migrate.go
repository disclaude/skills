package postgres

import (
	"context"
	"embed"
	"errors"
	"fmt"
	"io/fs"

	"github.com/golang-migrate/migrate/v4"
	"github.com/golang-migrate/migrate/v4/database"
	migratepgx "github.com/golang-migrate/migrate/v4/database/pgx/v5"
	"github.com/golang-migrate/migrate/v4/source"
	"github.com/golang-migrate/migrate/v4/source/iofs"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/jackc/pgx/v5/stdlib"
)

//go:embed migrations/*.up.sql
var Migrations embed.FS

// Two instances may start at once, and IF NOT EXISTS alone fails in that race.
const createVersionSchema = `
BEGIN;
SELECT pg_advisory_xact_lock(hashtext('acme/shop version schema'));
CREATE SCHEMA IF NOT EXISTS migration;
COMMIT;`

// Config accepts the pool_… settings of a URL, which pgx alone sends to the server as unknown.
func Config(url string) (*pgx.ConnConfig, error) {
	config, err := pgxpool.ParseConfig(url)
	if err != nil {
		// The cause may contain the password.
		return nil, errors.New("not a PostgreSQL URL")
	}
	return config.ConnConfig, nil
}

// Migrate brings the database to the newest migration; main calls it before Open.
func Migrate(ctx context.Context, url string) error {
	return withMigrator(
		ctx,
		url,
		func(migrator *migrate.Migrate, files source.Driver) error {
			if ahead, err := isAhead(migrator, files); err != nil || ahead {
				return err
			}
			return migrator.Up()
		},
	)
}

// MigrateTo stops at a version. Only the test of a single migration needs it.
func MigrateTo(
	ctx context.Context,
	url string,
	version uint,
) error {
	return withMigrator(
		ctx,
		url,
		func(migrator *migrate.Migrate, _ source.Driver) error { return migrator.Migrate(version) },
	)
}

func withMigrator(
	ctx context.Context,
	url string,
	move func(*migrate.Migrate, source.Driver) error,
) (err error) {
	config, err := Config(url)
	if err != nil {
		return err
	}
	db := stdlib.OpenDB(*config)
	defer func() { err = errors.Join(err, db.Close()) }()
	// golang-migrate creates its version table first, so the schema has to exist.
	if _, err := db.ExecContext(ctx, createVersionSchema); err != nil {
		return fmt.Errorf("create version schema: %w", err)
	}
	files, err := iofs.New(Migrations, "migrations")
	if err != nil {
		return fmt.Errorf("read migrations: %w", err)
	}
	driver, err := migratepgx.WithInstance(
		db,
		&migratepgx.Config{SchemaName: "migration", MigrationsTable: "version"},
	)
	if err != nil {
		return fmt.Errorf("prepare migrations: %w", withoutSQL(err))
	}
	migrator, err := migrate.NewWithInstance(
		"iofs",
		files,
		"pgx5",
		driver,
	)
	if err != nil {
		return errors.Join(fmt.Errorf("prepare migrations: %w", err), driver.Close())
	}
	defer func() {
		sourceErr, driverErr := migrator.Close()
		err = errors.Join(
			err,
			sourceErr,
			driverErr,
		)
	}()
	if err := move(migrator, files); err != nil && !errors.Is(err, migrate.ErrNoChange) {
		return fmt.Errorf("migrate: %w", withoutSQL(err))
	}
	return nil
}

// isAhead reports that a newer version has migrated the database: this one was pinned to go back.
// Up would fail, because it does not find the file of that migration.
func isAhead(migrator *migrate.Migrate, files source.Driver) (bool, error) {
	applied, dirty, err := migrator.Version()
	if errors.Is(err, migrate.ErrNilVersion) {
		return false, nil
	}
	if err != nil {
		return false, fmt.Errorf("read version: %w", withoutSQL(err))
	}
	newest, err := files.First()
	for err == nil {
		var next uint
		if next, err = files.Next(newest); err == nil {
			newest = next
		}
	}
	if !errors.Is(err, fs.ErrNotExist) {
		return false, fmt.Errorf("read migrations: %w", err)
	}
	return !dirty && applied > newest, nil
}

// withoutSQL drops the statement that golang-migrate puts into its error.
func withoutSQL(err error) error {
	if failed, ok := errors.AsType[database.Error](err); ok && failed.OrigErr != nil {
		return failed.OrigErr
	}
	return err
}
