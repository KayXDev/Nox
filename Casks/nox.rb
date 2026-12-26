cask "nox" do
  version "1.0.2"
  sha256 "db899482832e123e566f2f75a065887b5a3f41cf4a2adea65c3da4f99f9582eb"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
