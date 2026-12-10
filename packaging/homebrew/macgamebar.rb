cask "macgamebar" do
  arch arm: "arm64"

  version "0.3.3"
  # Maintainers: replace :no_check with the SHA-256 digest from dist/SHA256SUMS.txt
  # when publishing a tagged GitHub Release.
  sha256 :no_check

  url "https://github.com/CatFoxVoyager/MacGameBar/releases/download/v#{version}/MacGameBar-#{version}-#{arch}.dmg"
  name "MacGameBar"
  desc "Controller-driven macOS Game Bar overlay for Xbox Play and Steam"
  homepage "https://github.com/CatFoxVoyager/MacGameBar"

  depends_on macos: ">= :sequoia"

  app "MacGameBar.app"

  zap trash: [
    "~/Library/Application Support/MacGameBar",
    "~/Library/Caches/com.macgamebar.MacGameBar",
    "~/Library/Preferences/com.macgamebar.MacGameBar.plist",
  ]
end
