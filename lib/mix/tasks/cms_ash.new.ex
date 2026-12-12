defmodule Mix.Tasks.CmsAsh.New do
  @moduledoc """
  Creates a new CodeMySpec app that is an Ash app.

      $ mix cms_ash.new PATH [--module MODULE] [--app APP] [cms.new's flags]

  Runs `mix cms.new` (the cms_new archive must be installed), then makes the
  app an Ash one:

    * Ash, AshPostgres, AshPhoenix and `simple_sat` in `mix.exs`, pinned
      exactly (`simple_sat`, not `picosat_elixir`, which is a NIF the browser
      preview cannot load), and `ash_cms_utils` as a git dependency
    * the repo an `AshPostgres.Repo` with `ash-functions`
    * an example `Notes` domain and its `Note` resource, with the migrations
      and resource snapshots `mix ash.codegen initial` writes for them
    * `ash_domains` and Ash's settings for a new app in `config/config.exs`,
      and Ash in `.formatter.exs`

  Needs Ecto on Postgres, so `--no-ecto`, `--database` other than postgres
  and `--umbrella` are refused. Dependencies are not fetched: run
  `mix deps.get` in the new app.
  """

  @shortdoc "Creates a new CodeMySpec app with Ash"

  use Mix.Task

  @switches [app: :string, module: :string, ecto: :boolean, database: :string, umbrella: :boolean]

  @impl true
  def run(argv) do
    {opts, args, _} = OptionParser.parse(argv, switches: @switches)

    path =
      case args do
        [path | _] -> path
        [] -> Mix.raise("Expected PATH to be given. Usage: mix cms_ash.new PATH")
      end

    refuse(opts)

    unless Mix.Task.get("cms.new") do
      Mix.raise("""
      mix cms_ash.new runs mix cms.new, which is not installed. Install it with:

          mix archive.install github Code-My-Spec/cms_new
      """)
    end

    Mix.Task.run(
      "cms.new",
      Enum.reject(argv, &(&1 in ~w(--install --no-install))) ++ ["--no-install"]
    )

    app = opts[:app] || Path.basename(Path.expand(path))
    module = opts[:module] || Macro.camelize(app)
    CmsAshNew.ashify(Path.expand(path), app, module)

    Mix.shell().info("""

    #{module} is an Ash app. Fetch its dependencies in #{path}:

        $ mix deps.get
    """)
  end

  defp refuse(opts) do
    cond do
      opts[:umbrella] -> Mix.raise("mix cms_ash.new does not support --umbrella")
      opts[:ecto] == false -> Mix.raise("mix cms_ash.new needs Ecto: --no-ecto is refused")
      opts[:database] not in [nil, "postgres"] -> Mix.raise("mix cms_ash.new needs Postgres")
      true -> :ok
    end
  end
end
