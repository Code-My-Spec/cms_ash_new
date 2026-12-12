# cms_ash_new

`mix cms_ash.new`: a CodeMySpec app that is an Ash app.

It runs `mix cms.new` (from [cms_new](https://github.com/Code-My-Spec/cms_new),
which must be installed beside it) and then makes that app an Ash one:

- Ash, AshPostgres, AshPhoenix and `simple_sat` in `mix.exs`, pinned
  exactly. `simple_sat`, not `picosat_elixir`: that one is a NIF, which the
  browser preview cannot load.
- `ash_cms_utils` (the checks that read the app as Ash) as a git dependency
  at a commit.
- The repo an `AshPostgres.Repo` with `ash-functions`.
- An example `Notes` domain and its `Note` resource (policies, code
  interface), with the migrations and resource snapshots `mix ash.codegen
  initial` writes for them, so `mix ash.codegen --check` passes.
- `ash_domains` and Ash's settings for a new app in `config/config.exs`, and
  Ash in `.formatter.exs`.

Sign-in (AshAuthentication) is not here: the Ash plugin's scaffold skill adds
it.

## Install

    mix archive.install github Code-My-Spec/cms_new
    mix archive.install github Code-My-Spec/cms_ash_new

## Usage

    mix cms_ash.new my_app [cms.new's flags]
    cd my_app && mix deps.get

It needs Ecto on Postgres: `--no-ecto`, another `--database` and
`--umbrella` are refused.

## How it stays thin

Everything that is not Ash comes from cms_new. The edits here find their
places by text cms_new writes, and stop with the place's name when one is
missing. The suite generates with cms_new at the commit `mix.exs` names;
take a new cms_new by moving that ref and running `mix test`.

Taking a new ash_postgres: generate an app, delete its migrations and
snapshots under `priv/`, run `mix ash.codegen initial`, and copy what it
writes into `templates/` (the app's module as `<%= @app_module %>`; the
notes snapshot without its `"hash"` line, which is computed when an app is
generated).
