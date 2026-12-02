# Homebrew cask for Conan, published via the schnaq/homebrew-tap repo
# (tap name: schnaq/tap). scripts/update-cask.sh rewrites the version and
# sha256 lines on each release and syncs this file into the tap.
#
# The token "conan" collides with homebrew-core's conan *formula* (the C++
# package manager), but casks in a custom tap are namespaced — install with:
#   brew install --cask schnaq/tap/conan
cask "conan" do
  version "1.1.1"
  sha256 "e5683695fe6ecbafc23ca863a9611f29dc199e6e080d12da0ab4e88d4d58678e"

  url "https://github.com/schnaq/conan/releases/download/v#{version}/Conan-#{version}.dmg"
  name "Conan"
  desc "Menu-bar time tracker for parallel projects, layered on top of watson"
  homepage "https://github.com/schnaq/conan"

  livecheck do
    url :url
    strategy :github_latest
  end

  # Conan self-updates via Sparkle; `brew upgrade` skips it unless --greedy.
  auto_updates true
  depends_on macos: :ventura

  app "Conan.app"

  zap trash: [
    "~/Library/Application Support/Conan",
    "~/Library/Preferences/com.schnaq.conan.plist",
  ]
end
