cask "nox" do
  version "0.9.4"
  sha256 "d65ca554d9bfc3ff76173bf8c04c7a0f4ee8085c19a9eeb95b3cc4e3d4b2af5f"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
