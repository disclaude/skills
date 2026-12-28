// Command jetgen writes gen/ from a freshly migrated database.
package main

import (
	"context"
	"errors"
	"fmt"
	"os"

	generator "github.com/go-jet/jet/v2/generator/postgres"
	"github.com/jackc/pgx/v5/stdlib"

	"acme.example/shop/internal/postgres"
	"acme.example/shop/internal/postgres/postgrestest"
)

func main() {
	if err := generate(context.Background(), "gen"); err != nil {
		fmt.Fprintln(os.Stderr, "jetgen:", err)
		os.Exit(1)
	}
}

func generate(ctx context.Context, directory string) (err error) {
	address, drop, err := postgrestest.Migrated(ctx)
	if err != nil {
		return err
	}
	defer func() { err = errors.Join(err, drop()) }()
	config, err := postgres.Config(address)
	if err != nil {
		return err
	}
	db := stdlib.OpenDB(*config)
	defer func() { err = errors.Join(err, db.Close()) }()
	for _, schema := range []string{"sales", "catalog", "stock"} {
		if err := generator.GenerateDB(
			db,
			schema,
			directory,
		); err != nil {
			return fmt.Errorf("generate %s: %w", schema, err)
		}
	}
	return nil
}
