package main

import (
	"io/fs"
	"os"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"acme.example/shop/internal/postgres/postgrestest"
)

func TestMain(m *testing.M) { postgrestest.Main(m) }

func TestGenerate_TheCheckedInCodeMatchesTheMigrations(t *testing.T) {
	t.Parallel()
	fresh := t.TempDir()
	require.NoError(t, generate(t.Context(), fresh))

	generated := contents(t, fresh)

	require.NotEmpty(t, generated)
	assert.Equal(
		t,
		generated,
		contents(t, "../../gen"),
	)
}

func contents(t *testing.T, directory string) map[string]string {
	t.Helper()
	files := os.DirFS(directory)
	found := map[string]string{}
	require.NoError(t, fs.WalkDir(
		files,
		".",
		func(path string, entry fs.DirEntry, err error) error {
			if err != nil || entry.IsDir() {
				return err
			}
			content, err := fs.ReadFile(files, path)
			found[path] = string(content)
			return err
		},
	))
	return found
}
