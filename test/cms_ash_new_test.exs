defmodule Mix.Tasks.CmsAsh.NewTest do
  use ExUnit.Case, async: false

  @tmp Path.expand("../tmp", __DIR__)

  setup do
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(Mix.Shell.IO) end)

    dir = Path.join(@tmp, "run#{System.unique_integer([:positive])}")
    File.rm_rf!(dir)
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir}
  end

  defp generate(dir, flags \\ []) do
    path = Path.join(dir, "ash_blog")
    Mix.Tasks.CmsAsh.New.run([path, "--no-version-check" | flags])
    Mix.Task.reenable("cms.new")
    Mix.Task.reenable("phx.new")
    path
  end

  defp read(path, file), do: File.read!(Path.join(path, file))

  test "the app cms.new writes, made an Ash app", %{dir: dir} do
    path = generate(dir)

    # cms.new's app is there.
    assert read(path, "lib/ash_blog_web/application.ex") =~ "AshBlogWeb.Application"

    mix = read(path, "mix.exs")

    for dep <- ~w(ash ash_postgres ash_phoenix simple_sat),
        do: assert(mix =~ ~r/\{:#{dep}, "\d+\.\d+\.\d+[^"]*"\}/, "#{dep} is pinned exactly")

    assert mix =~
             ~r/\{:ash_cms_utils,\s+github: "Code-My-Spec\/ash_cms_utils",\s+ref: "[0-9a-f]{40}"/

    assert mix =~ ~s({:client_utils, ">= 0.0.0"})
    refute mix =~ "{:picosat_elixir"

    assert read(path, "lib/ash_blog/repo.ex") =~ "use AshPostgres.Repo, otp_app: :ash_blog"

    config = read(path, "config/config.exs")
    assert config =~ "ecto_repos: [AshBlog.Repo],\n  ash_domains: [AshBlog.Notes]"
    assert config =~ "config :ash,"

    {formatter, _} = Code.eval_string(read(path, ".formatter.exs"))
    assert formatter[:import_deps] == [:ecto, :ecto_sql, :ash, :ash_postgres, :phoenix]
    assert formatter[:plugins] == [Spark.Formatter, Phoenix.LiveView.HTMLFormatter]

    assert read(path, "lib/ash_blog/notes.ex") =~ "defmodule AshBlog.Notes do"
    assert read(path, "lib/ash_blog/notes/note.ex") =~ "authorizers: [Ash.Policy.Authorizer]"

    assert read(path, "priv/repo/migrations/20260101000000_initial_extensions_1.exs") =~
             "defmodule AshBlog.Repo.Migrations.InitialExtensions1 do"

    assert read(path, "priv/repo/migrations/20260101000001_initial.exs") =~
             "create table(:notes"

    assert read(path, "priv/resource_snapshots/repo/extensions.json") =~ ~s("ash-functions")

    # The hash ash_postgres writes: of the snapshot's JSON without it.
    snapshot = read(path, "priv/resource_snapshots/repo/notes/20260101000001.json")
    assert snapshot =~ ~s("repo": "Elixir.AshBlog.Repo")
    [_, hash] = Regex.run(~r/\n  "hash": "([0-9A-F]{64})",/, snapshot)
    without = String.replace(snapshot, ~s(\n  "hash": "#{hash}",), "")
    assert hash == :sha256 |> :crypto.hash(without) |> Base.encode16()
  end

  test "--no-html: the Spark formatter is the only plugin", %{dir: dir} do
    path = generate(dir, ["--no-html"])
    {formatter, _} = Code.eval_string(read(path, ".formatter.exs"))
    assert formatter[:plugins] == [Spark.Formatter]
  end

  test "--module and --app name the Ash modules", %{dir: dir} do
    path = generate(dir, ["--app", "shop", "--module", "Store"])
    assert read(path, "lib/shop/notes.ex") =~ "defmodule Store.Notes do"
    assert read(path, "config/config.exs") =~ "ash_domains: [Store.Notes]"
  end

  test "what Ash cannot run on is refused before anything is written", %{dir: dir} do
    for flags <- [["--no-ecto"], ["--database", "sqlite3"], ["--umbrella"]] do
      assert_raise Mix.Error, fn -> generate(dir, flags) end
      refute File.exists?(Path.join(dir, "ash_blog"))
    end
  end
end
