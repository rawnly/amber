package cli

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/spf13/cobra"
)

var initShells = []string{"bash", "zsh", "sh", "fish"}

func initCommand() *cobra.Command {
	var root string
	cmd := &cobra.Command{
		Use:   "init <shell>",
		Short: "Print shell code that puts plugin programs on PATH",
		Long: "Print shell code that adds the shared plugin bin directory (<root>/.amber/bin) to PATH, " +
			"where plugin builds install their programs.\n\n" +
			"  bash, zsh, sh:  eval \"$(amber init zsh)\"\n" +
			"  fish:           amber init fish | source\n\n" +
			"The directory comes from the default plugin root, not from Rex; pass --root when amber.setup sets a different root.",
		Args:      cobra.ExactArgs(1),
		ValidArgs: initShells,
		RunE: func(cmd *cobra.Command, args []string) error {
			if root == "" {
				var err error
				if root, err = defaultRoot(); err != nil {
					return err
				}
			}
			if !filepath.IsAbs(root) {
				return errors.New("--root must be an absolute path")
			}
			code, err := initCode(args[0], filepath.Join(root, ".amber", "bin"))
			if err != nil {
				return err
			}
			_, err = fmt.Fprint(cmd.OutOrStdout(), code)
			return err
		},
	}
	cmd.Flags().StringVar(&root, "root", "", "plugin root, when amber.setup sets one (default $XDG_DATA_HOME/rex/plugins or ~/.local/share/rex/plugins)")
	return cmd
}

// defaultRoot mirrors the plugin root amber.lua uses when setup sets none.
func defaultRoot() (string, error) {
	if data := os.Getenv("XDG_DATA_HOME"); filepath.IsAbs(data) {
		return filepath.Join(data, "rex", "plugins"), nil
	}
	home := os.Getenv("HOME")
	if !filepath.IsAbs(home) {
		return "", errors.New("HOME is not set; pass --root")
	}
	return filepath.Join(home, ".local", "share", "rex", "plugins"), nil
}

// initCode returns code for shell that prepends dir to PATH unless it is
// already there, so sourcing it twice changes nothing.
func initCode(shell, dir string) (string, error) {
	switch shell {
	case "bash", "zsh", "sh":
		q := posixQuote(dir)
		return fmt.Sprintf("case \":$PATH:\" in\n  *:%s:*) ;;\n  *) export PATH=%s\":$PATH\" ;;\nesac\n", q, q), nil
	case "fish":
		q := fishQuote(dir)
		return fmt.Sprintf("contains -- %s $PATH; or set -gx PATH %s $PATH\n", q, q), nil
	}
	return "", fmt.Errorf("unsupported shell %q; use one of %s", shell, strings.Join(initShells, ", "))
}

func posixQuote(s string) string {
	return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'"
}

func fishQuote(s string) string {
	return "'" + strings.NewReplacer(`\`, `\\`, "'", `\'`).Replace(s) + "'"
}
