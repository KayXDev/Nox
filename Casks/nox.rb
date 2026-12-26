cask "nox" do
  version "1.0.0"
  sha256 "09a3bbede3e989a71339be1f75f7d64a6cec81dc87d6538eef3eeb22586f1571"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
