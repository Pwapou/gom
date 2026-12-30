cask "gom" do
  version "4.0"
  sha256 "036087809b19d662f38d4addab88c5e1af9ca2cbf5f3979fc77bcacebf17d1cf"

  url "https://github.com/Pwapou/gom/releases/download/v#{version}/gom.dmg"
  name "gom"
  desc "Keep your Mac awake using app rules and timers"
  homepage "https://github.com/Pwapou/gom"

  depends_on arch: :arm64
  depends_on macos: :ventura

  app "gom.app"
  binary "#{appdir}/gom.app/Contents/Resources/gom-run"
end
