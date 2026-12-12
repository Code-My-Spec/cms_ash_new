defmodule CmsAshNew.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :cms_ash_new,
      version: @version,
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      package: [
        licenses: ["MIT"],
        links: %{"GitHub" => "https://github.com/Code-My-Spec/cms_ash_new"}
      ]
    ]
  end

  def application do
    [extra_applications: [:logger, :eex, :crypto]]
  end

  # `mix cms_ash.new` runs `mix cms.new` and makes its app an Ash one, so the
  # cms_new archive must be installed beside this one. The suite generates
  # with cms_new at the commit below (its main); the edits here find their
  # places in what that commit writes, so take a new cms_new by moving this
  # ref and running the suite.
  defp deps do
    [
      {:cms_new,
       github: "Code-My-Spec/cms_new",
       ref: "4e29b3946691f5295f78608d092c14f5b2ebbdf6",
       only: :test}
    ]
  end
end
