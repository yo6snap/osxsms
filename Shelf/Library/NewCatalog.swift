// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

/// What File > New Catalog… writes, where the player says: a few games that their authors give away, with
/// their pages, and our two demos. The player brings the files. It shows the format by example.
enum NewCatalog {
  static let text = """
    // The games of this shelf, from left to right. Only "file" is required.
    //
    // A path starts from the folder of this catalog, or from the folders that
    // "files" and "covers" name. A * in the name of a file stands for any
    // characters, such as a version: the last file by name is the game.
    //
    // The authors of the first five games give them away. A second click on a
    // box whose game is not here offers its page. The last two are demos of our
    // own, and their pages have their boxes too: put the pictures next to this
    // catalog, and remove the // before "cover".
    {
      // files: "~/Games",             // the folder of the games
      // covers: "~/Pictures/Boxes",   // the folder of the scans of the boxes
      games: [
        {
          file: "StygianQuest-SMS-*.zip",
          title: "Stygian Quest",
          author: "Naarshakta",        // printed on the cover that the app draws
          year: 2024,
          page: "https://www.smspower.org/Homebrew/StygianQuest-SMS",
        },
        {
          file: "LunarSkirmish-SMS-*.zip",
          title: "Lunar Skirmish",
          author: "eruiz00",
          year: 2025,
          page: "https://www.smspower.org/Homebrew/LunarSkirmish-SMS",
        },
        {
          file: "YokaiNinja-SMS-*.zip",
          title: "Yōkai Ninja",
          author: "ichigo and RushJet1",
          year: 2025,
          page: "https://www.smspower.org/Homebrew/YokaiNinja-SMS",
        },
        {
          file: "HeroesAgainstDemons-SMS-*.zip",
          title: "Heroes Against Demons",
          author: "ichigo and LOVEPENGUIN",
          year: 2020,
          page: "https://www.smspower.org/Homebrew/HeroesAgainstDemons-SMS",
        },
        {
          file: "BaraBur*-SMS-*.zip",
          title: "Bara Burū",
          author: "Kagesan",
          year: 2016,
          box: "slim",                 // the thin box of the card games
          // region: "EU",             // for sale in Europe; "US" without this line
          // cover: "Bara Buru.png",   // the paper insert laid flat: back, spine, front
          page: "https://www.smspower.org/Homebrew/BaraBurū-SMS",
        },
        {
          file: "copper.sms",
          title: "Copper",
          author: "Claude and yo6",
          year: 2026,
          // cover: "copper-box.png",
          page: "https://github.com/yo6snap/osxsms/releases/tag/copper-v1.0",
        },
        {
          file: "copper-xmas.sms",
          title: "Copper Xmas",
          author: "Santa Claude and yo6",
          year: 2026,
          box: "slim",
          // cover: "copper-xmas-box.png",
          page: "https://github.com/yo6snap/osxsms/releases/tag/copper-xmas-v1.0",
        },
      ],
    }

    """
}
