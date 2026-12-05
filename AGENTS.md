# FIND YOURSELF の開発

Godot 4.6.3 の通常起動シーンは `main.tscn`。UIや3Dを変更するときは、該当するプロジェクトスキルを毎回参照する。

- UI、HUD、地図、操作案内では `.agents/skills/ui-ux-pro-max/SKILL.md` を読み、`python3 .agents/skills/ui-ux-pro-max/scripts/search.py "visible keyboard focus" --domain ux` のように実際の課題を検索する。画面実装はGodotのControlとThemeを使う。
- 建築、照明、PBR素材、カメラでは `.agents/skills/3dviz-pro-max/SKILL.md` を読み、同ディレクトリで `python3 scripts/search.py "emissive practical light"` を実行する。採用するレコードを `scripts/resolve.py` で確認し、GodotのForward+、Blender、既存の世界座標・床支持に合わせて適用する。
- 表示規則と導入元は [インターフェース設計](docs/interface-design.md)。v44の15層、480店舗ID、昇降設備、探索とセーブの互換性を保つ。見た目は実ゲームの同一視点で、操作は通常の入力経路で確認する。
