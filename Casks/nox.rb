cask "nox" do
  version "1.4.0"
  sha256 "6be919c02f58e04bd6e2e366da1c025e068f07aede2ad832f9774f5bf124236d"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
