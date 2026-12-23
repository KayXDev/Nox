cask "nox" do
  version "0.9.0"
  sha256 "0fd09488e9a4282a623a3f115a95bcf17ca63085dcd45dd1339d66b3a411ff33"

  url "https://github.com/KayXDev/Nox/releases/download/v#{version}/Nox.dmg"
  name "Nox"
  desc "Small bat that lives in the notch: a pet and an assistant for coding agents"
  homepage "https://github.com/KayXDev/Nox"

  depends_on arch: :arm64
  depends_on macos: ">= :tahoe"

  app "Nox.app"

  zap trash: "~/Library/Application Support/Nox"
end
