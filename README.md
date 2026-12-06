# Godot Showcase

Godot 4 で作れるものを試すためのデモ集です。
素材ファイルは使わず、すべて GDScript のコードで組み立てています。

## 起動方法

1. Godot 4.7 (Standard 版) を公式サイトから入手して展開する
2. Godot を起動し、プロジェクトマネージャーで「インポート」から `project.godot` を選ぶ
3. 開いたら F5 (または右上の再生ボタン) で実行

コマンドラインなら `Godot_v4.7.2-stable_win64.exe --path i:\dev\GoDot\App01` でも起動できます。

## デモ一覧

| デモ | 試せる機能 |
|---|---|
| 2D Platformer | CharacterBody2D、カメラ追従、パララックス、Tween |
| 3D Physics Playground | PBR、影、空、グロー、自作シェーダー、剛体 |
| Particles & Shaders | GPU パーティクル、canvas_item シェーダー |
| Top-down Shooter | `_draw()` による自前描画、ゲームループ |
| UI / Tool App | お絵かき、Todo の保存 (user://)、各種ウィジェット |

共通キー: Esc でメニューに戻る、F11 で全画面切り替え。

## ファイル構成

- `main.gd` メニュー画面
- `global.gd` 自動読み込み (入力設定、Esc、F11)
- `demos/*.gd` 各デモ本体 (シーンはスクリプト付きのノード 1 つだけ)
