cask "nox" do
  version "1.3.0"
  sha256 "791b054b6170885741a62d7636c73a6b1ecb7f77ae722ff0f7315441cae7ca8f"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
