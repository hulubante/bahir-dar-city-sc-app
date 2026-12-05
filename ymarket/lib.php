<?php
/* Youtopia Market — shared code for the public API and the admin panel.
   Data lives outside the website folder: /home/<account>/ym-private/market.sqlite */
if (!defined('YM')) { http_response_code(403); exit; }

date_default_timezone_set('Africa/Addis_Ababa');
define('YM_ROOT', __DIR__);
define('YM_PRIVATE', dirname(__DIR__) . '/ym-private');
define('YM_UPLOADS', __DIR__ . '/uploads');

/* market categories and sub-categories — keep in step with index.html */
const YM_CATS = [
  'veh' => ['Vehicles', ['Cars', 'Motorcycles & Bajaj', 'Trucks & Heavy Vehicles', 'Vehicle Parts & Accessories']],
  'prop' => ['Property', ['Houses & Apartments for Rent', 'Houses & Apartments for Sale', 'Land & Plots', 'Commercial Property']],
  'phone' => ['Phones & Tablets', ['Mobile Phones', 'Tablets', 'Phone Accessories']],
  'elec' => ['Electronics', ['Communication Systems', 'TV & Audio', 'Computers & Laptops', 'Solar & Power']],
  'home' => ['Home, Furniture & Appliances', ['Furniture', 'Home Appliances', 'Kitchenware', 'Home Décor']],
  'fashion' => ['Fashion', ['Clothing', 'Shoes', 'Bags', 'Watches & Jewellery', 'Traditional Wear']],
  'beauty' => ['Beauty & Personal Care', ['Hair Care', 'Skin Care', 'Fragrances', 'Makeup']],
  'serv' => ['Services', ['Cleaning', 'Repair Services', 'Events & Catering', 'Transport & Moving']],
  'build' => ['Repair & Construction', ['Building Materials', 'Electrical & Plumbing', 'Tools & Hardware']],
  'equip' => ['Commercial Equipment & Tools', ['Bakery & Food Processing', 'Commercial Cooking & Snacks', 'Industrial Machinery']],
  'leis' => ['Leisure & Activities', ['Sports & Fitness', 'Musical Instruments', 'Books & Games']],
  'kids' => ['Babies & Kids', ['Baby Care', 'Toys', "Kids' Clothing"]],
  'food' => ['Food, Agriculture & Farming', ['Agricultural Machinery', 'Food & Beverages', 'Coffee & Spices', 'Seeds & Farm Inputs']],
  'pets' => ['Animals & Pets', ['Livestock', 'Pets', 'Animal Feed']],
  'jobs' => ['Jobs', ['Full-time', 'Part-time', 'Internships']],
  'cv' => ['Seeking Work - CVs', ['Office & Admin', 'Technical & Engineering', 'Sales & Marketing']],
  'biz' => ['Business & Industry', ['Business for Sale', 'Wholesale', 'Office Equipment']],
];

const YM_DEFAULTS = [
  'market_name' => 'Youtopia Market',
  'seller_name' => 'Epower Trading PLC',
  'address' => 'Garad Building, 1st Floor, Office No. 6, Wolo Sefer, Addis Ababa',
  'phone' => '+251903202092',
  'whatsapp' => '251903202092',
  'email' => '',
  'hours' => 'Monday – Friday, 8:30 AM – 6:00 PM',
  'brand' => 'green',
  'notice' => '',
];

function db(): PDO {
  static $pdo = null;
  if ($pdo) return $pdo;
  if (!is_dir(YM_PRIVATE)) { @mkdir(YM_PRIVATE, 0700, true); }
  $pdo = new PDO('sqlite:' . YM_PRIVATE . '/market.sqlite', null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
  $pdo->exec('PRAGMA journal_mode=WAL; PRAGMA busy_timeout=4000;');
  $pdo->exec("CREATE TABLE IF NOT EXISTS users (id INTEGER PRIMARY KEY, username TEXT UNIQUE NOT NULL, pass TEXT NOT NULL, created INTEGER NOT NULL, last_login INTEGER)");
  $pdo->exec("CREATE TABLE IF NOT EXISTS settings (k TEXT PRIMARY KEY, v TEXT)");
  $pdo->exec("CREATE TABLE IF NOT EXISTS products (id INTEGER PRIMARY KEY, name TEXT NOT NULL, cat TEXT NOT NULL, sub TEXT NOT NULL DEFAULT '', description TEXT NOT NULL DEFAULT '', specs TEXT NOT NULL DEFAULT '{}', images TEXT NOT NULL DEFAULT '[]', price INTEGER, unit TEXT NOT NULL DEFAULT '', featured INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'visible', sort INTEGER NOT NULL DEFAULT 0, source TEXT NOT NULL DEFAULT '', created INTEGER NOT NULL, updated INTEGER NOT NULL)");
  $pdo->exec("CREATE TABLE IF NOT EXISTS quotes (id INTEGER PRIMARY KEY, created INTEGER NOT NULL, name TEXT, company TEXT, phone TEXT, email TEXT, location TEXT, city TEXT, country TEXT, lat REAL, lng REAL, deliver_to TEXT, payment TEXT, notes TEXT, items TEXT NOT NULL DEFAULT '[]', status TEXT NOT NULL DEFAULT 'new', admin_note TEXT NOT NULL DEFAULT '', who TEXT)");
  $pdo->exec("CREATE TABLE IF NOT EXISTS login_fail (who TEXT, at INTEGER)");
  return $pdo;
}
function q(string $sql, array $a = []): PDOStatement { $s = db()->prepare($sql); $s->execute($a); return $s; }
function all(string $sql, array $a = []): array { return q($sql, $a)->fetchAll(); }
function one(string $sql, array $a = []): ?array { $r = q($sql, $a)->fetch(); return $r ?: null; }
function h($s): string { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }

function setting(string $k): string {
  static $c = null;
  if ($c === null) { $c = []; foreach (all('SELECT k, v FROM settings') as $r) $c[$r['k']] = $r['v']; }
  return $c[$k] ?? (YM_DEFAULTS[$k] ?? '');
}
function setting_set(string $k, string $v): void { q('INSERT INTO settings (k, v) VALUES (?, ?) ON CONFLICT(k) DO UPDATE SET v=excluded.v', [$k, $v]); }

function who_hash(): string { return substr(hash('sha256', ($_SERVER['REMOTE_ADDR'] ?? '') . '|ym'), 0, 16); }

/* first run: bring in the products already shown on the market (products.json from epowereth.com) */
function seed_products(): int {
  if ((int)(one('SELECT COUNT(*) n FROM products')['n'] ?? 0) > 0) return 0;
  $f = YM_ROOT . '/products.json';
  if (!is_file($f)) return 0;
  $d = json_decode((string)file_get_contents($f), true);
  $map = ['Bakery & Food Processing' => 'equip', 'Commercial Cooking & Snacks' => 'equip', 'Agricultural Machinery' => 'food', 'Communication Systems' => 'elec'];
  $n = 0; $t = time();
  foreach (($d['products'] ?? []) as $i => $p) {
    q('INSERT INTO products (name, cat, sub, description, specs, images, price, featured, status, sort, source, created, updated) VALUES (?,?,?,?,?,?,NULL,?,?,?,?,?,?)', [
      $p['name'], $map[$p['type']] ?? 'biz', $p['type'], $p['description'] ?? '', json_encode($p['specs'] ?? new stdClass(), JSON_UNESCAPED_UNICODE),
      json_encode($p['images'] ?? [], JSON_UNESCAPED_SLASHES), !empty($p['featured']) ? 1 : 0, 'visible', $i, 'epowereth.com', $t, $t]);
    $n++;
  }
  return $n;
}

function product_out(array $p): array {
  return ['id' => (int)$p['id'], 'name' => $p['name'], 'cat' => $p['cat'], 'sub' => $p['sub'], 'description' => $p['description'],
    'specs' => json_decode($p['specs'], true) ?: new stdClass(), 'images' => json_decode($p['images'], true) ?: [],
    'price' => $p['price'] === null ? null : (int)$p['price'], 'unit' => $p['unit'], 'featured' => (bool)$p['featured']];
}

/* save an uploaded image as a resized WebP (re-encoding drops anything that isn't picture data) */
function save_image(array $f): ?string {
  if (($f['error'] ?? 1) !== UPLOAD_ERR_OK || !is_uploaded_file($f['tmp_name'])) return null;
  $info = @getimagesize($f['tmp_name']);
  if (!$info || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP, IMAGETYPE_GIF], true)) return null;
  $src = match ($info[2]) { IMAGETYPE_JPEG => @imagecreatefromjpeg($f['tmp_name']), IMAGETYPE_PNG => @imagecreatefrompng($f['tmp_name']), IMAGETYPE_WEBP => @imagecreatefromwebp($f['tmp_name']), IMAGETYPE_GIF => @imagecreatefromgif($f['tmp_name']) };
  if (!$src) return null;
  if ($info[2] === IMAGETYPE_JPEG && function_exists('exif_read_data')) {
    $o = (int)(@exif_read_data($f['tmp_name'])['Orientation'] ?? 1);
    if ($o === 3) $src = imagerotate($src, 180, 0); elseif ($o === 6) $src = imagerotate($src, -90, 0); elseif ($o === 8) $src = imagerotate($src, 90, 0);
  }
  $w = imagesx($src); $hgt = imagesy($src); $max = 1400;
  $s = min(1, $max / max($w, $hgt)); $nw = max(1, (int)round($w * $s)); $nh = max(1, (int)round($hgt * $s));
  $dst = imagecreatetruecolor($nw, $nh);
  imagealphablending($dst, false); imagesavealpha($dst, true);
  imagefilledrectangle($dst, 0, 0, $nw, $nh, imagecolorallocatealpha($dst, 255, 255, 255, 127));
  imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $hgt);
  $dir = YM_UPLOADS . '/' . date('Y/m');
  if (!is_dir($dir)) @mkdir($dir, 0755, true);
  $name = bin2hex(random_bytes(10)) . '.webp';
  if (!imagewebp($dst, "$dir/$name", 82)) return null;
  return '/uploads/' . date('Y/m') . '/' . $name;
}
