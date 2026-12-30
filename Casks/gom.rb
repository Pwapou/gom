cask "gom" do
  version "4.1.0"
  sha256 "41688787b185d5e1389ad2fe605390a902987b3810e516f234adaf090d8ca3cf"

  url "https://github.com/Pwapou/gom/releases/download/v#{version}/gom.zip"
  name "gom"
  desc "Keep your Mac awake using app rules, Terminal jobs, downloads, and timers"
  homepage "https://pwapou.github.io/gom/"

  depends_on macos: :ventura

  app "gom.app"
  binary "#{appdir}/gom.app/Contents/Resources/gom-run"
end
