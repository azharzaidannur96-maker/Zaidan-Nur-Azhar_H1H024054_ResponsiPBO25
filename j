<?php
// index.php
// PRTC Simulator - PHP Native single-file app
// Requirements: PHP with write permission to ./data/
// Place in htdocs/www and open http://localhost/yourfolder/index.php

date_default_timezone_set('Asia/Jakarta');
$dataDir = __DIR__ . '/data';
if (!is_dir($dataDir)) mkdir($dataDir, 0777, true);

// ---------- Persistence helpers ----------
function read_json($file, $default = []) {
    if (!file_exists($file)) return $default;
    $c = file_get_contents($file);
    $d = json_decode($c, true);
    return $d === null ? $default : $d;
}
function write_json($file, $data) {
    file_put_contents($file, json_encode($data, JSON_PRETTY_PRINT));
}

// ---------- OOP Design ----------
// Abstraction: Abstract base class for Pokemon
abstract class PokemonAbstract {
    // Encapsulation: private properties
    private $name;
    private $type;
    private $level;
    private $hp;
    private $special; // description of special move

    public function __construct($name, $type, $level, $hp, $special) {
        $this->name = $name;
        $this->type = $type;
        $this->level = (int)$level;
        $this->hp = (int)$hp;
        $this->special = $special;
    }

    // Encapsulation -> getters & setters
    public function getName() { return $this->name; }
    public function getType() { return $this->type; }
    public function getLevel() { return $this->level; }
    public function getHP() { return $this->hp; }
    public function getSpecial() { return $this->special; }

    protected function setLevel($lvl) { $this->level = (int)$lvl; }
    protected function setHP($hp) { $this->hp = (int)$hp; }

    // Abstraction: define methods that subclasses must/should implement
    abstract public function specialMove(); // Polymorphism: different type-specific special moves
    // train is implemented here to provide baseline behaviour, can be overridden (polymorphism)
    public function train($trainType, $intensity) {
        // Default generic training logic using type multipliers (affects inheritance polymorphism)
        $mult = $this->getTypeMultiplier($trainType);
        // effect formulas (simple, deterministic)
        $level_gain = max(0, floor($intensity * 0.1 * $mult));
        $hp_gain = max(0, floor($intensity * 2 * $mult)); // each intensity point gives ~2 HP *mult

        $before = ['level' => $this->getLevel(), 'hp' => $this->getHP()];
        $this->setLevel($this->getLevel() + $level_gain);
        $this->setHP($this->getHP() + $hp_gain);
        $after = ['level' => $this->getLevel(), 'hp' => $this->getHP()];

        // Return details of training result
        return [
            'trainType' => $trainType,
            'intensity' => $intensity,
            'before' => $before,
            'after' => $after,
            'level_gain' => $level_gain,
            'hp_gain' => $hp_gain,
            'special_description' => $this->specialMove()
        ];
    }

    // Polymorphism helper: multiplier based on Pokemon type and training type
    // Subclasses can override to implement more nuanced behaviour
    protected function getTypeMultiplier($trainType) {
        // Default multipliers for types vs training tasks
        // e.g., Electric better at Speed, Fire better at Attack, Water balanced, Grass better at Defense, Bug (Metapod) better at Defense
        $map = [
            'Electric' => ['Attack'=>0.9,'Defense'=>1.0,'Speed'=>1.3],
            'Fire'     => ['Attack'=>1.4,'Defense'=>0.9,'Speed'=>1.0],
            'Water'    => ['Attack'=>1.0,'Defense'=>1.0,'Speed'=>1.0],
            'Grass'    => ['Attack'=>1.0,'Defense'=>1.3,'Speed'=>0.9],
            'Bug'      => ['Attack'=>0.7,'Defense'=>1.5,'Speed'=>0.8]
        ];
        $type = $this->getType();
        if (!isset($map[$type])) $type = 'Water';
        return isset($map[$type][$trainType]) ? $map[$type][$trainType] : 1.0;
    }
}

// Inheritance: Concrete Pokemon class
class Pokemon extends PokemonAbstract {
    public function specialMove() {
        // Generic fallback special move
        return $this->getName() . " uses a basic special move!";
    }

    // Could override train() if necessary for specifics
}

// Further inheritance: Type-specific classes overriding specialMove (polymorphism)
class BugPokemon extends Pokemon {
    public function specialMove() {
        // For metapod (Bug), Harden is a typical special move
        return $this->getName() . " uses Harden! (raises defense temporarily)";
    }
}
class FirePokemon extends Pokemon {
    public function specialMove() {
        return $this->getName() . " uses Flame Burst! (powerful fire attack)";
    }
}
class ElectricPokemon extends Pokemon {
    public function specialMove() {
        return $this->getName() . " uses Thunder Shock! (may increase speed)";
    }
}
// other types could be added similarly...

// Trainer class - demonstrates composition & behavior
class Trainer {
    private $name;
    private $pokemon; // Pokemon object

    public function __construct($name, PokemonAbstract $pokemon) {
        $this->name = $name;
        $this->pokemon = $pokemon;
    }

    public function getPokemon() { return $this->pokemon; }

    // wrapper to call pokemon's train method
    public function doTrain($trainType, $intensity) {
        return $this->pokemon->train($trainType, $intensity);
    }
}

// ---------- Data initialization ----------
$pokemonFile = $dataDir . '/pokemon.json';
$historyFile = $dataDir . '/history.json';

// If pokemon file not exists, generate one automatically (Metapod)
if (!file_exists($pokemonFile)) {
    $metapod = [
        'name' => 'Metapod',
        'type' => 'Bug',      // influences training style
        'level' => 5,         // initial level
        'hp' => 50,           // initial HP
        'special' => 'Harden (raises defense)'
    ];
    write_json($pokemonFile, $metapod);
}

// Load pokemon data
$pokeData = read_json($pokemonFile, []);
// instantiate appropriate class based on type (demonstrates polymorphism/inheritance)
switch ($pokeData['type']) {
    case 'Bug': $pokemonObj = new BugPokemon($pokeData['name'], $pokeData['type'], $pokeData['level'], $pokeData['hp'], $pokeData['special']); break;
    case 'Fire': $pokemonObj = new FirePokemon($pokeData['name'], $pokeData['type'], $pokeData['level'], $pokeData['hp'], $pokeData['special']); break;
    case 'Electric': $pokemonObj = new ElectricPokemon($pokeData['name'], $pokeData['type'], $pokeData['level'], $pokeData['hp'], $pokeData['special']); break;
    default: $pokemonObj = new Pokemon($pokeData['name'], $pokeData['type'], $pokeData['level'], $pokeData['hp'], $pokeData['special']); break;
}

// Create a Trainer
$trainer = new Trainer('You (PRTC Trainer)', $pokemonObj);

// --------- Handle training form submission ----------
$trainResult = null;
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['action']) && $_POST['action'] === 'train') {
    $type = $_POST['train_type'] ?? 'Attack';
    $intensity = floatval($_POST['intensity'] ?? 1);
    if ($intensity < 0) $intensity = 1;

    // Call OOP method train()
    $trainResult = $trainer->doTrain($type, $intensity);

    // Save update back to pokemon.json (persist level & hp)
    $pokeData['level'] = $trainResult['after']['level'];
    $pokeData['hp'] = $trainResult['after']['hp'];
    write_json($pokemonFile, $pokeData);

    // Save history entry
    $hist = read_json($historyFile, []);
    $entry = [
        'timestamp' => date('Y-m-d H:i:s'),
        'pokemon' => $pokeData['name'],
        'type' => $type,
        'intensity' => $intensity,
        'before_level' => $trainResult['before']['level'],
        'after_level' => $trainResult['after']['level'],
        'before_hp' => $trainResult['before']['hp'],
        'after_hp' => $trainResult['after']['hp'],
        'special' => $trainResult['special_description']
    ];
    $hist[] = $entry;
    write_json($historyFile, $hist);
}

// ---------- Simple Router for pages ----------
$page = $_GET['page'] ?? 'home';

// --- HTML UI (basic, no framework) ---
function nav() {
    echo '<nav style="margin-bottom:10px;">';
    echo '<a href="?page=home">Beranda</a> | ';
    echo '<a href="?page=train">Mulai Latihan</a> | ';
    echo '<a href="?page=history">Riwayat Latihan</a>';
    echo '</nav>';
}

?><!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>PRTC - Pokémon Training Simulator</title>
    <style>
        body { font-family: Arial, sans-serif; padding: 20px; max-width:900px; margin:auto; }
        .card { border:1px solid #ddd; padding:15px; border-radius:6px; margin-bottom:12px; background:#fafafa; }
        .muted { color:#666; font-size:0.9em; }
        table { border-collapse:collapse; width:100%; }
        th,td { border:1px solid #ddd; padding:8px; text-align:left; }
    </style>
</head>
<body>
    <h1>PRTC — Pokémon Research & Training Center</h1>
    <?php nav(); ?>

<?php if ($page === 'home'): ?>
    <h2>Halaman Beranda</h2>
    <div class="card">
        <h3><?php echo htmlspecialchars($pokemonObj->getName()); ?> (<?php echo htmlspecialchars($pokemonObj->getType()); ?>)</h3>
        <p><strong>Level awal:</strong> <?php echo $pokemonObj->getLevel(); ?></p>
        <p><strong>HP awal:</strong> <?php echo $pokemonObj->getHP(); ?></p>
        <p><strong>Jurus spesial:</strong> <?php echo htmlspecialchars($pokemonObj->getSpecial()); ?></p>
        <p class="muted">Catatan: tipe Pokémon memengaruhi gaya pelatihan, peningkatan kemampuan, dan efektivitas jurus spesial.</p>
        <p>
            <a href="?page=train">Mulai Latihan</a> |
            <a href="?page=history">Riwayat Latihan</a>
        </p>
    </div>

    <h4>Bagaimana tipe memengaruhi pelatihan (contoh)</h4>
    <div class="card">
        <ul>
            <li><strong>Bug (Metapod)</strong>: terbaik pada <em>Defense</em>, lambat pada <em>Attack</em> dan <em>Speed</em>. Jurus spesial cenderung menaikkan pertahanan.</li>
            <li><strong>Fire</strong>: cenderung cepat naik Attack.</li>
            <li><strong>Electric</strong>: efektif meningkatkan Speed.</li>
            <li><strong>Water / Grass</strong>: lebih seimbang atau fokus ke Defense.</li>
        </ul>
    </div>

<?php elseif ($page === 'train'): ?>
    <h2>Halaman Latihan Pokémon</h2>
    <div class="card">
        <h3>Latih: <?php echo htmlspecialchars($pokemonObj->getName()); ?> (Level <?php echo $pokemonObj->getLevel(); ?>, HP <?php echo $pokemonObj->getHP(); ?>)</h3>

        <?php if ($trainResult !== null): ?>
            <div style="padding:10px;border:1px solid #cfc;background:#f7fff7;margin-bottom:10px;">
                <strong>Hasil Latihan Terbaru:</strong><br>
                Jenis latihan: <?php echo htmlspecialchars($trainResult['trainType']); ?><br>
                Intensitas: <?php echo htmlspecialchars($trainResult['intensity']); ?><br>
                Level: <?php echo $trainResult['before']['level']; ?> → <?php echo $trainResult['after']['level']; ?> (gain <?php echo $trainResult['level_gain']; ?>)<br>
                HP: <?php echo $trainResult['before']['hp']; ?> → <?php echo $trainResult['after']['hp']; ?> (gain <?php echo $trainResult['hp_gain']; ?>)<br>
                Deskripsi jurus spesial: <?php echo htmlspecialchars($trainResult['special_description']); ?>
            </div>
        <?php endif; ?>

        <form method="post" action="?page=train" class="card">
            <input type="hidden" name="action" value="train">
            <label>Jenis latihan:
                <select name="train_type">
                    <option>Attack</option>
                    <option>Defense</option>
                    <option>Speed</option>
                </select>
            </label>
            <br><br>
            <label>Intensitas (angka; mis. 1-100): <input type="number" name="intensity" value="10" min="1" step="0.1"></label>
            <br><br>
            <button type="submit">Latih Sekarang</button>
        </form>

        <p><a href="?page=home">Kembali ke Beranda</a> | <a href="?page=history">Riwayat Latihan</a></p>
    </div>

<?php elseif ($page === 'history'): ?>
    <h2>Halaman Riwayat Latihan</h2>
    <div class="card">
        <?php
            $history = read_json($historyFile, []);
            if (empty($history)) {
                echo "<p>Belum ada riwayat latihan.</p>";
            } else {
                echo '<table><thead><tr><th>#</th><th>Waktu</th><th>Jenis Latihan</th><th>Intensitas</th><th>Level (sebelum → sesudah)</th><th>HP (sebelum → sesudah)</th><th>Jurus Spesial</th></tr></thead><tbody>';
                $i = 1;
                foreach ($history as $h) {
                    echo '<tr>';
                    echo '<td>' . $i++ . '</td>';
                    echo '<td>' . htmlspecialchars($h['timestamp']) . '</td>';
                    echo '<td>' . htmlspecialchars($h['type']) . '</td>';
                    echo '<td>' . htmlspecialchars($h['intensity']) . '</td>';
                    echo '<td>' . htmlspecialchars($h['before_level']) . ' → ' . htmlspecialchars($h['after_level']) . '</td>';
                    echo '<td>' . htmlspecialchars($h['before_hp']) . ' → ' . htmlspecialchars($h['after_hp']) . '</td>';
                    echo '<td>' . htmlspecialchars($h['special']) . '</td>';
                    echo '</tr>';
                }
                echo '</tbody></table>';
            }
        ?>
        <p><a href="?page=home">Kembali ke Beranda</a> | <a href="?page=train">Mulai Latihan</a></p>
        <form method="post" action="?page=history" onsubmit="return confirm('Hapus seluruh riwayat latihan?');">
            <input type="hidden" name="action" value="clear_history">
            <button type="submit">Hapus Riwayat Latihan</button>
        </form>
    </div>

<?php endif; ?>

<?php
// handle history clearing after html to make POST work on same script
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['action']) && $_POST['action'] === 'clear_history') {
    write_json($historyFile, []);
    header('Location: ?page=history');
    exit;
}
?>

    <hr>
    <p class="muted">PRTC Simulator • PHP Native • Implementasi OOP: Abstraction, Encapsulation, Inheritance, Polymorphism</p>
</body>
</html>
