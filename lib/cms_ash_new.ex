defmodule CmsAshNew do
  @moduledoc """
  Makes an app `mix cms.new` wrote an Ash app (see `Mix.Tasks.CmsAsh.New`).

  The edits to cms.new's files find their places by text that file has. When
  a place is not found the run stops and names it, so a change in cms_new
  fails here instead of writing a half-Ash app.
  """

  require EEx

  # Pinned exactly: a generated app takes these versions.
  @ash_deps """
        # Ash, pinned exactly. simple_sat is the policy SAT solver: picosat_elixir
        # is a NIF and cannot run in the browser preview.
        {:ash, "3.41.0"},
        {:ash_postgres, "2.16.0"},
        {:ash_phoenix, "2.3.26"},
        {:simple_sat, "0.1.4"},
  """

  # The checks that read the app as Ash (`mix ash_cms_utils.check`).
  @ash_cms_utils """
        {:ash_cms_utils,
         github: "Code-My-Spec/ash_cms_utils",
         ref: "b8affd277fa84bc38454eaa147b0b6b0146ba19d",
         only: [:dev, :test]},
  """

  @ash_config """
  # Ash's settings for a new app (what `mix igniter.install ash` writes).
  config :ash,
    allow_forbidden_field_for_relationships_by_default: true,
    include_embedded_source_by_default?: false,
    show_keysets_for_all_actions?: false,
    default_page_type: :keyset,
    policies: [no_filter_static_forbidden_reads?: false],
    keep_read_action_loads_when_loading?: false,
    default_actions_require_atomic?: true,
    read_action_after_action_hooks_in_order?: true,
    bulk_actions_default_to_errors?: true,
    transaction_rollback_on_error?: true,
    redact_sensitive_values_in_errors?: true,
    default_string_length_count: :codepoints

  """

  @templates Path.expand("../templates", __DIR__)

  # Each template and the path it is written to; `:app` is the app's name.
  @files [
    {"notes.ex.eex", "lib/:app/notes.ex"},
    {"note.ex.eex", "lib/:app/notes/note.ex"},
    {"initial_extensions_1.exs.eex",
     "priv/repo/migrations/20260101000000_initial_extensions_1.exs"},
    {"initial.exs.eex", "priv/repo/migrations/20260101000001_initial.exs"},
    {"notes_snapshot.json.eex", "priv/resource_snapshots/repo/notes/20260101000001.json"}
  ]

  @external_resource Path.join(@templates, "extensions.json")
  @extensions File.read!(Path.join(@templates, "extensions.json"))

  for {template, _target} <- @files do
    @external_resource Path.join(@templates, template)
    EEx.function_from_file(:defp, :"render_#{template}", Path.join(@templates, template), [
      :assigns
    ])
  end

  @doc "Makes the app at `path`, named `app` with module `module`, an Ash app."
  @spec ashify(Path.t(), String.t(), String.t()) :: :ok
  def ashify(path, app, module) do
    assigns = [app_name: app, app_module: module]

    edit(path, "mix.exs", [
      {~s(      {:postgrex, ">= 0.0.0"},\n), &(&1 <> @ash_deps)},
      {~s(      {:client_utils, ">= 0.0.0"},\n), &(&1 <> @ash_cms_utils)}
    ])

    edit(path, "config/config.exs", [
      {"  ecto_repos: [#{module}.Repo]", &(&1 <> ",\n  ash_domains: [#{module}.Notes]")},
      {"# Configure the endpoint\n", &(@ash_config <> &1)}
    ])

    edit(path, ".formatter.exs", [
      {"import_deps: [:ecto, :ecto_sql, :phoenix],",
       fn _ -> "import_deps: [:ecto, :ecto_sql, :ash, :ash_postgres, :phoenix]," end},
      formatter_plugins(path)
    ])

    write(path, "lib/#{app}/repo.ex", repo(app, module))
    write(path, "priv/resource_snapshots/repo/extensions.json", @extensions)

    for {template, target} <- @files do
      contents = apply_template(template, assigns)
      write(path, String.replace(target, ":app", app), contents)
    end

    :ok
  end

  defp apply_template("notes_snapshot.json.eex", assigns),
    do: assigns |> render_template("notes_snapshot.json.eex") |> with_snapshot_hash()

  defp apply_template(template, assigns), do: render_template(assigns, template)

  for {template, _target} <- @files do
    defp render_template(assigns, unquote(template)),
      do: unquote(:"render_#{template}")(Map.new(assigns))
  end

  # ash_postgres writes a SHA-256 (upper-case hex) of the snapshot's JSON
  # without its hash, and that JSON names the app's repo.
  defp with_snapshot_hash(json) do
    json = String.trim_trailing(json)
    hash = :sha256 |> :crypto.hash(json) |> Base.encode16()
    anchor = ~s(  "has_create_action": true,\n)
    replace!(json, anchor, anchor <> ~s(  "hash": "#{hash}",\n), "the notes snapshot")
  end

  # The Spark formatter goes before LiveView's; under --no-html there is none.
  defp formatter_plugins(path) do
    if File.read!(Path.join(path, ".formatter.exs")) =~
         "plugins: [Phoenix.LiveView.HTMLFormatter]" do
      {"plugins: [Phoenix.LiveView.HTMLFormatter]",
       fn _ -> "plugins: [Spark.Formatter, Phoenix.LiveView.HTMLFormatter]" end}
    else
      {~s(  subdirectories: ["priv/*/migrations"],\n), &(&1 <> "  plugins: [Spark.Formatter],\n")}
    end
  end

  defp repo(app, module) do
    """
    defmodule #{module}.Repo do
      use AshPostgres.Repo, otp_app: :#{app}

      @impl true
      def installed_extensions, do: ["ash-functions"]

      @impl true
      def min_pg_version, do: %Version{major: 16, minor: 0, patch: 0}
    end
    """
  end

  defp edit(path, file, edits) do
    full = Path.join(path, file)

    contents =
      Enum.reduce(edits, File.read!(full), fn {anchor, change}, contents ->
        replace!(contents, anchor, change.(anchor), file)
      end)

    File.write!(full, contents)
  end

  defp replace!(contents, anchor, replacement, file) do
    if String.contains?(contents, anchor) do
      String.replace(contents, anchor, replacement, global: false)
    else
      Mix.raise("cms_ash.new: #{file} has no #{inspect(anchor)}; cms_new changed what it writes")
    end
  end

  defp write(path, target, contents) do
    Mix.Generator.create_file(Path.join(path, target), contents, force: true)
  end
end
