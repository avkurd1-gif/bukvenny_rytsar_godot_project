# Куда класть готовые кадры

## Рыцарь
assets/characters/knight/animations/idle/
assets/characters/knight/animations/attack/
assets/characters/knight/animations/hit/
assets/characters/knight/animations/victory/

## Кляксёнок
assets/characters/klaksyonok/animations/idle/
assets/characters/klaksyonok/animations/attack/
assets/characters/klaksyonok/animations/hit/
assets/characters/klaksyonok/animations/defeat/

Имена кадров:
knight_idle_01.png, knight_idle_02.png ...
klaksyonok_attack_01.png, klaksyonok_attack_02.png ...

Все кадры одной анимации:
- PNG с прозрачностью;
- один размер холста;
- одинаковый масштаб;
- персонаж стабильно расположен относительно центра.

В Godot кадры добавляются в AnimatedSprite2D -> SpriteFrames.
