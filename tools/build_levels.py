"""Write the authored greyboxes as ordinary, editable Godot scenes.

No procedural generation: all cover, gates, landmarks, and bodies are listed
below in world pixels. Run from any directory after editing these layouts.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class Layout:
    def __init__(self, title, width, height, spawn, exit_position):
        self.title, self.width, self.height = title, width, height
        self.spawn, self.exit = spawn, exit_position
        self.walls, self.sealed, self.gates, self.enemies, self.landmarks = [], [], [], [], []
        self.wall('North', width / 2, -12, width + 48, 24)
        self.wall('South', width / 2, height + 12, width + 48, 24)
        self.wall('West', -12, height / 2, 24, height)
        self.wall('East', width + 12, height / 2, 24, height)

    def wall(self, name, x, y, w, h, sealed=False):
        (self.sealed if sealed else self.walls).append((name, x, y, w, h))

    def vertical(self, name, x, y0, y1):
        self.wall(name, x, (y0 + y1) / 2, 24, y1 - y0, True)

    def horizontal(self, name, y, x0, x1):
        self.wall(name, (x0 + x1) / 2, y, x1 - x0, 24, True)

    def gate(self, name, key, x, y, w, h):
        self.gates.append((name, key, x, y, w, h))

    def enemy(self, name, x, y, gun=False, key=0):
        self.enemies.append((name, x, y, gun, key))

    def landmark(self, label, x, y, w, h, style='bay'):
        self.landmarks.append((label, x, y, w, h, style))

    def write(self, filename, boss=False):
        def n(value):
            return f'{value:g}'

        def vec(x, y):
            return f'Vector2({n(x)}, {n(y)})'

        lines = ['[gd_scene format=3]', '',
                 '[ext_resource type="PackedScene" path="res://scenes/body.tscn" id="body"]',
                 '[ext_resource type="Script" path="res://scripts/key_gate.gd" id="gate"]',
                 '[ext_resource type="Script" path="res://scripts/level_exit.gd" id="exit"]', '']
        for name, x, y, w, h in self.walls + self.sealed:
            lines += [f'[sub_resource type="RectangleShape2D" id="{name}"]',
                      f'size = {vec(w, h)}', '']
        lines += ['[node name="Layout" type="Node2D"]',
                  f'metadata/level_bounds = Rect2(0, 0, {self.width}, {self.height})', '']
        for parent, walls in [('Walls', self.walls), ('SealedWalls', self.sealed)]:
            lines += [f'[node name="{parent}" type="StaticBody2D" parent="."]',
                      'collision_mask = 2']
            if parent == 'Walls':
                lines += [f'metadata/level_title = "{self.title}"', 'metadata/landmarks = [{']
                for index, (label, x, y, w, h, style) in enumerate(self.landmarks):
                    if index:
                        lines += ['}, {']
                    lines += [f'"label": "{label}",', f'"rect": Rect2({x}, {y}, {w}, {h}),',
                              f'"style": "{style}"']
                lines += ['}]']
            lines += ['']
            for name, x, y, w, h in walls:
                lines += [f'[node name="{name}" type="CollisionShape2D" parent="{parent}"]',
                          f'position = {vec(x, y)}', f'shape = SubResource("{name}")', '']
        lines += ['[node name="Gates" type="Node2D" parent="."]', '']
        for name, key, x, y, w, h in self.gates:
            lines += [f'[node name="{name}" type="StaticBody2D" parent="Gates"]',
                      f'position = {vec(x, y)}', 'collision_mask = 2',
                      'script = ExtResource("gate")', f'key_id = {key}',
                      f'gate_size = {vec(w, h)}', '']
        lines += ['[node name="Exit" type="Node2D" parent="."]',
                  f'position = {vec(*self.exit)}', 'script = ExtResource("exit")', '',
                  '[node name="Bodies" type="Node2D" parent="."]', '',
                  '[node name="PlayerBody" parent="Bodies" instance=ExtResource("body")]',
                  f'position = {vec(*self.spawn)}', 'player_controlled = true', '']
        for name, x, y, gun, key in self.enemies:
            lines += [f'[node name="{name}" parent="Bodies" instance=ExtResource("body")]',
                      f'position = {vec(x, y)}']
            if gun:
                lines += ['has_gun = true']
            if key:
                lines += [f'key_mask = {key}']
            if boss:
                lines += ['scale = Vector2(2, 2)', 'max_health = 1000.0', 'is_boss = true']
            lines += ['']
        (ROOT / 'scenes/levels' / filename).write_text('\n'.join(lines))


def wrong_side():
    m = Layout('THE WRONG SIDE', 1920, 1280, (160, 896), (1808, 704))
    # A tall intake loop folds into a wide office, then a dock and exit alley.
    m.vertical('IntakeNorth', 608, 0, 272)
    m.vertical('IntakeSouth', 608, 432, 1280)
    m.horizontal('DockLintelWest', 640, 608, 1344)
    m.horizontal('DockLintelEast', 640, 1536, 1920)
    m.vertical('AlleyNorth', 1696, 640, 976)
    m.vertical('AlleySouth', 1696, 1136, 1280)
    m.gate('Alpha', 0, 608, 352, 24, 160)
    m.gate('Beta', 1, 1440, 640, 192, 24)
    m.gate('Gamma', 2, 1696, 1056, 24, 160)
    m.wall('QueueCounter', 288, 760, 32, 400)
    m.wall('QueueHead', 376, 560, 208, 32)
    m.wall('IntakeBench', 160, 352, 128, 48)
    m.wall('ServiceCounter', 848, 320, 32, 320)
    m.wall('OfficeDesk', 1040, 464, 160, 32)
    m.wall('CarrierBooth', 1088, 304, 32, 224)
    m.wall('FilingCabinets', 1456, 208, 192, 64)
    m.wall('DockForkliftMast', 1040, 848, 32, 224)
    m.wall('DockForkliftLoad', 1160, 960, 272, 32)
    m.wall('DockPallets', 1424, 1088, 128, 64)
    m.enemy('IntakeGuard', 208, 656)
    m.enemy('QueueGuard', 368, 656)
    m.enemy('RedCarrier', 432, 256, key=1)
    m.enemy('OfficeUsher', 720, 176)
    m.enemy('CounterGunner', 912, 352, gun=True)
    m.enemy('BlueCarrier', 1168, 288, key=2)
    m.enemy('OfficeGunner', 1456, 416, gun=True)
    m.enemy('DockEscort', 1248, 816)
    m.enemy('YellowCarrier', 880, 1008, gun=True, key=4)
    m.enemy('DockLoader', 944, 1152)
    m.enemy('AlleyGunner', 1808, 848, gun=True)
    m.enemy('AlleyGuard', 1808, 1136)
    m.landmark('INTAKE', 48, 400, 480, 640, 'queue')
    m.landmark('BACK OFFICE', 688, 80, 896, 464, 'office')
    m.landmark('LOADING DOCK', 688, 720, 912, 480, 'loading')
    m.landmark('DEPARTURES', 1736, 688, 136, 496, 'lane')
    m.write('level_1.tscn')


def switchyard():
    m = Layout('SWITCHYARD', 2240, 1280, (1120, 1152), (800, 64))
    # Two independent wings connect to opposite sides of a sealed core.
    m.vertical('FreightNorth', 704, 0, 704)
    m.vertical('FreightSouth', 704, 896, 960)
    m.vertical('MaintenanceNorth', 1536, 0, 704)
    m.vertical('MaintenanceSouth', 1536, 896, 960)
    m.horizontal('CrossingSouth', 960, 704, 1536)
    m.horizontal('FreightBack', 512, 0, 704)
    m.horizontal('MaintenanceBack', 512, 1536, 2240)
    m.horizontal('DispatchWest', 512, 704, 896)
    m.horizontal('DispatchEast', 512, 1088, 1536)
    m.vertical('DispatchDogleg', 1088, 320, 512)
    m.vertical('ExitEast', 928, 0, 256)
    m.horizontal('ExitLintelWest', 256, 704, 752)
    m.horizontal('ExitLintelEast', 256, 912, 928)
    m.gate('Alpha', 0, 704, 800, 24, 192)
    m.gate('Beta', 1, 1536, 800, 24, 192)
    m.gate('Gamma', 2, 832, 256, 160, 24)
    m.wall('FreightDivider', 480, 768, 32, 320)
    m.wall('FreightStack', 192, 576, 192, 64)
    m.wall('FreightSouthPallet', 272, 1088, 160, 96)
    m.wall('MaintenanceDivider', 1776, 848, 32, 352)
    m.wall('DispatchBench', 1920, 608, 192, 32)
    m.wall('MaintenancePallet', 1984, 1056, 192, 64)
    m.wall('CrossingWestBaffle', 976, 800, 32, 192)
    m.wall('CrossingEastBaffle', 1248, 688, 32, 224)
    m.wall('CrossingSouthIsland', 1120, 928, 160, 32)
    m.wall('DispatchDesk', 1232, 304, 192, 32)
    m.enemy('FreightApproach', 896, 1152)
    m.enemy('RedCarrier', 400, 768, key=1)
    m.enemy('FreightGunner', 560, 864, gun=True)
    m.enemy('MaintenanceApproach', 1344, 1152)
    m.enemy('MaintenanceGunner', 1680, 864, gun=True)
    m.enemy('BlueCarrier', 1872, 768, gun=True, key=2)
    m.enemy('CrossingWestGunner', 848, 800, gun=True)
    m.enemy('CrossingEastGunner', 1392, 704, gun=True)
    m.enemy('CrossingFlanker', 1120, 864)
    m.enemy('DispatchApproach', 992, 640)
    m.enemy('DispatchGunner', 1200, 416, gun=True)
    m.enemy('YellowCarrier', 1328, 176, key=4)
    m.enemy('DispatchClerk', 1008, 304)
    m.enemy('DispatchEscort', 1424, 448)
    m.enemy('ExitGuard', 800, 176)
    m.enemy('ExitGunner', 864, 112, gun=True)
    m.landmark('FREIGHT', 96, 544, 512, 624, 'loading')
    m.landmark('MAINTENANCE', 1600, 544, 544, 624, 'office')
    m.landmark('CROSSING', 784, 560, 672, 336, 'crossing')
    m.landmark('DISPATCH', 976, 48, 480, 400, 'office')
    m.landmark('ARRIVALS', 832, 1024, 576, 192, 'lane')
    m.write('level_2.tscn')


def borrowed_exit():
    m = Layout('THE BORROWED EXIT', 2304, 1536, (224, 1408), (272, 1216))
    # An offset sealed vault; the return pocket is next to arrival but cannot
    # be entered from that side. Its only entrance is Gamma from the vault.
    m.vertical('CheckpointNorth', 640, 0, 272)
    m.vertical('CheckpointMiddle', 640, 432, 976)
    m.vertical('CheckpointSouth', 640, 1136, 1536)
    m.horizontal('VaultNorth', 640, 640, 1536)
    m.horizontal('VaultSouth', 1280, 640, 1536)
    m.vertical('VaultEastNorth', 1536, 640, 864)
    m.vertical('VaultEastSouth', 1536, 1056, 1280)
    m.horizontal('ReturnNorth', 896, 192, 640)
    m.horizontal('ReturnSouth', 1280, 192, 640)
    m.vertical('ReturnWest', 192, 896, 1280)
    m.gate('Alpha', 0, 640, 352, 24, 160)
    m.gate('Beta', 1, 1536, 960, 24, 192)
    m.gate('Gamma', 2, 640, 1056, 24, 160)
    m.wall('CheckpointDivider', 288, 704, 32, 256)
    m.wall('CheckpointBarricade', 432, 448, 224, 32)
    m.wall('SecurityBooth', 848, 320, 32, 288)
    m.wall('SecurityDesk', 1120, 416, 192, 32)
    m.wall('RingBaffle', 1632, 480, 32, 224)
    m.wall('CarrierBooth', 1840, 864, 32, 288)
    m.wall('RingSouthPallet', 2016, 1248, 192, 96)
    m.wall('VaultEntryDesk', 1264, 944, 32, 192)
    m.wall('VaultHook', 992, 848, 32, 256)
    m.wall('VaultHookFoot', 896, 976, 224, 32)
    m.wall('ReturnDivider', 320, 1088, 256, 32)
    m.enemy('ArrivalGuard', 96, 1168)
    m.enemy('CheckpointGunner', 384, 752, gun=True)
    m.enemy('RedCarrier', 432, 320, key=1)
    m.enemy('CheckpointWatch', 208, 496, gun=True)
    m.enemy('SecurityGunner', 912, 352, gun=True)
    m.enemy('SecurityClerk', 1104, 224)
    m.enemy('RingPatrol', 1440, 416)
    m.enemy('BlueCarrier', 1920, 864, gun=True, key=2)
    m.enemy('RingGunner', 1760, 1088, gun=True)
    m.enemy('RingEscort', 2112, 640)
    m.enemy('VaultDoorGunner', 1408, 944, gun=True)
    m.enemy('VaultEscort', 1200, 1152)
    m.enemy('VaultNorthGunner', 1184, 752, gun=True)
    m.enemy('YellowCarrier', 816, 816, key=4)
    m.enemy('VaultRearGunner', 816, 1120, gun=True)
    m.enemy('VaultRearGuard', 944, 1088)
    m.enemy('ReturnNorthGunner', 320, 1008, gun=True)
    m.enemy('ReturnNorthGuard', 512, 960)
    m.enemy('ReturnSouthGuard', 320, 1168)
    m.enemy('ReturnSouthGunner', 512, 1184, gun=True)
    m.landmark('CHECKPOINT', 64, 240, 480, 592, 'queue')
    m.landmark('SECURITY RING', 720, 96, 784, 448, 'office')
    m.landmark('INNER APPROACH', 1616, 608, 592, 720, 'loading')
    m.landmark('VAULT', 720, 704, 736, 496, 'vault')
    m.landmark('RETURN', 240, 928, 352, 288, 'lane')
    m.landmark('ARRIVALS', 208, 1328, 352, 144, 'lane')
    m.write('level_3.tscn')


def demolition_court():
    m = Layout('DEMOLITION COURT', 1536, 1024, (256, 768), (128, 128))
    m.wall('WestIsland', 448, 352, 192, 96)
    m.wall('NorthIsland', 976, 288, 160, 160)
    m.wall('EastIsland', 1104, 704, 192, 96)
    m.enemy('TankBoss', 688, 768)
    m.landmark('DEMOLITION', 128, 96, 1280, 832, 'crossing')
    m.write('level_boss.tscn', boss=True)


if __name__ == '__main__':
    wrong_side()
    switchyard()
    borrowed_exit()
    demolition_court()
    print('Wrote the three handcrafted objective maps and the boss court.')
