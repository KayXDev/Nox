cask "nox" do
  version "0.9.3"
  sha256 "2752c014fe728dcdcdad6e0d22b351cf4df16ba25fb1f756ff61d7f0d1a59a5e"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
