<?php
/* Bazargebeya market — shared code for the public API and the admin panel.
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
  'market_name' => 'Bazargebeya',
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
  /* marketplace accounts: buyers and sellers (one phone can have one buyer and one seller account) */
  $pdo->exec("CREATE TABLE IF NOT EXISTS accounts (id INTEGER PRIMARY KEY, role TEXT NOT NULL, phone TEXT NOT NULL, pass TEXT NOT NULL, name TEXT NOT NULL, email TEXT NOT NULL DEFAULT '', city TEXT NOT NULL DEFAULT '', address TEXT NOT NULL DEFAULT '',
    business TEXT NOT NULL DEFAULT '', whatsapp TEXT NOT NULL DEFAULT '', about TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'active', admin_note TEXT NOT NULL DEFAULT '', created INTEGER NOT NULL, last_login INTEGER, UNIQUE(role, phone))");
  $cols = fn($t) => array_column($pdo->query("PRAGMA table_info($t)")->fetchAll(PDO::FETCH_ASSOC), 'name');
  $pc = $cols('products');
  if (!in_array('seller_id', $pc, true)) $pdo->exec("ALTER TABLE products ADD COLUMN seller_id INTEGER");
  $qc = $cols('quotes');
  foreach (['seller_id' => 'INTEGER', 'buyer_id' => 'INTEGER', 'grp' => "TEXT NOT NULL DEFAULT ''", 'reply' => "TEXT NOT NULL DEFAULT ''", 'reply_total' => 'INTEGER', 'replied' => 'INTEGER'] as $c => $t)
    if (!in_array($c, $qc, true)) $pdo->exec("ALTER TABLE quotes ADD COLUMN $c $t");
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

/* the seller shown on a product: a registered seller, or the market's own seller from Settings */
function seller_info(?array $acc): array {
  if ($acc) return ['id' => (int)$acc['id'], 'name' => $acc['business'] ?: $acc['name'], 'city' => $acc['city'], 'address' => $acc['address'],
    'phone' => $acc['phone'], 'whatsapp' => wa_number($acc['whatsapp'] ?: $acc['phone']), 'about' => $acc['about']];
  return ['id' => 0, 'name' => setting('seller_name'), 'city' => '', 'address' => setting('address'), 'phone' => setting('phone'), 'whatsapp' => wa_number(setting('whatsapp')), 'about' => '', 'hours' => setting('hours')];
}
function wa_number(string $v): string { $v = preg_replace('/\D/', '', $v); if (str_starts_with($v, '0')) $v = '251' . substr($v, 1); if (strlen($v) === 9) $v = '251' . $v; return $v; }
function phone_norm(string $v): string { $d = preg_replace('/\D/', '', $v); if (str_starts_with($d, '251')) $d = substr($d, 3); if (str_starts_with($d, '0')) $d = substr($d, 1); return strlen($d) === 9 ? '0' . $d : ''; }
function product_out(array $p, array $sellers = []): array {
  $sid = $p['seller_id'] === null ? 0 : (int)$p['seller_id'];
  return ['id' => (int)$p['id'], 'name' => $p['name'], 'cat' => $p['cat'], 'sub' => $p['sub'], 'description' => $p['description'],
    'specs' => json_decode($p['specs'], true) ?: new stdClass(), 'images' => json_decode($p['images'], true) ?: [],
    'price' => $p['price'] === null ? null : (int)$p['price'], 'unit' => $p['unit'], 'featured' => (bool)$p['featured'],
    'seller' => $sellers[$sid] ?? seller_info(null)];
}

/* ---------- buyer & seller sessions (separate from the admin session) ---------- */
function acct_session(): void {
  if (session_status() === PHP_SESSION_ACTIVE) return;
  $https = (($_SERVER['HTTPS'] ?? '') !== '' && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
  session_name('bzacct');
  /* the Android app sends its session id in a header instead of a cookie */
  $hs = (string)($_SERVER['HTTP_X_BZ_SESSION'] ?? '');
  if (empty($_COOKIE['bzacct']) && preg_match('/^[A-Za-z0-9,-]{22,128}$/', $hs)) session_id($hs);
  session_set_cookie_params(['lifetime' => 60 * 60 * 24 * 30, 'path' => '/', 'httponly' => true, 'samesite' => 'Lax', 'secure' => $https]);
  ini_set('session.gc_maxlifetime', (string)(60 * 60 * 24 * 30));
  session_start();
  if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(16));
}
function acct_me(string $role): ?array {
  acct_session();
  $id = (int)($_SESSION['acct_' . $role] ?? 0);
  if (!$id) return null;
  $a = one('SELECT * FROM accounts WHERE id=? AND role=?', [$id, $role]);
  if (!$a || ($role === 'buyer' && $a['status'] === 'suspended')) { unset($_SESSION['acct_' . $role]); return null; }
  return $a;
}
function acct_login_ok(string $role, string $phone, string $pass): array {
  $who = 'acct|' . who_hash();
  $fails = (int)(one('SELECT COUNT(*) n FROM login_fail WHERE who=? AND at>?', [$who, time() - 900])['n'] ?? 0);
  if ($fails >= 10) return [null, 'Too many wrong attempts. Wait 15 minutes and try again.'];
  $a = one('SELECT * FROM accounts WHERE role=? AND phone=?', [$role, phone_norm($phone)]);
  if (!$a || !password_verify($pass, $a['pass'])) { q('INSERT INTO login_fail (who, at) VALUES (?,?)', [$who, time()]); usleep(600000); return [null, 'Wrong phone number or password.']; }
  q('DELETE FROM login_fail WHERE who=?', [$who]);
  q('UPDATE accounts SET last_login=? WHERE id=?', [time(), $a['id']]);
  session_regenerate_id(true);
  $_SESSION['acct_' . $role] = (int)$a['id'];
  return [$a, ''];
}
function csrf_ok(): bool { acct_session(); return hash_equals($_SESSION['csrf'], (string)($_POST['csrf'] ?? '')); }
function csrf_in(): string { acct_session(); return '<input type="hidden" name="csrf" value="' . $_SESSION['csrf'] . '">'; }
function flash(?string $kind = null, ?string $msg = null) { acct_session(); if ($kind) { $_SESSION['flash'] = [$kind, $msg]; return null; } $f = $_SESSION['flash'] ?? null; unset($_SESSION['flash']); return $f; }
function go_to(string $url, string $msg = '', string $kind = 'ok'): void { if ($msg) flash($kind, $msg); header('Location: ' . $url); exit; }

/* page frame shared by the buyer account and seller pages */
function page_head(string $title, string $active = ''): void {
  header('X-Frame-Options: DENY'); header('X-Content-Type-Options: nosniff'); header('Referrer-Policy: same-origin');
  $name = h(setting('market_name'));
  $green = setting('brand') === 'blue' ? '#1546a0' : '#05572e';
  echo '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex">';
  echo '<title>' . h($title) . ' · ' . $name . '</title><link rel="icon" type="image/png" href="/brand/favicon.png"><meta name="theme-color" content="' . $green . '">';
  echo '<style>:root{--g:' . $green . ';--y:#ffc93c;--ink:#17171a;--mute:#62626a;--line:#e4e4e0;--bg:#f4f4f2;--err:#c4281f}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:15.5px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}a{color:var(--g)}
.top{background:var(--g);color:#fff;position:relative}.top::after{content:"";position:absolute;left:0;right:0;bottom:-8px;height:8px;background:repeating-linear-gradient(90deg,var(--g) 0 7px,var(--y) 7px 14px,#fffdf5 14px 21px,var(--ink) 21px 24px,#fffdf5 24px 28px)}
.top .in{max-width:1100px;margin:0 auto;padding:10px 16px;display:flex;align-items:center;gap:12px;flex-wrap:wrap}.top a.home{display:flex;align-items:center;gap:8px;color:#fff;text-decoration:none;font-weight:800;font-size:19px}
.top img{width:34px;height:34px;border-radius:8px;background:#fff}.top nav{display:flex;gap:4px;flex-wrap:wrap;margin-left:auto}.top nav a{color:#fff;text-decoration:none;padding:7px 11px;border-radius:8px;font-weight:600}.top nav a.on,.top nav a:hover{background:rgba(255,255,255,.16)}
.badge{background:var(--y);color:var(--ink);border-radius:999px;padding:0 7px;font-size:12px;font-weight:800;margin-left:4px}
main{max-width:1100px;margin:0 auto;padding:28px 16px 60px}h1{font-size:24px;margin:0 0 14px}h2{font-size:18px;margin:0 0 10px}
.card{background:#fff;border:1px solid var(--line);border-radius:14px;padding:18px;margin-bottom:16px}.narrow{max-width:460px;margin:20px auto}
.flash{border-radius:10px;padding:10px 14px;margin-bottom:16px;font-weight:600}.flash.ok{background:#e8f7ef;color:#0a5c33}.flash.err{background:#fdecea;color:#8a1c14}.flash.info{background:#fff6d6;color:#5a4700}
.f{margin-bottom:13px}.f label{display:block;font-weight:700;font-size:13px;margin-bottom:5px}.f input,.f select,.f textarea{width:100%;border:1px solid var(--line);border-radius:10px;padding:10px 12px;background:#fff;font:inherit}
.g2{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:0 14px}.muted{color:var(--mute)}.small{font-size:13px}
.btn{display:inline-block;border:0;border-radius:999px;padding:10px 20px;font-weight:800;cursor:pointer;text-decoration:none;background:var(--y);color:var(--ink);font:inherit;font-weight:800}
.btn.g{background:var(--g);color:#fff}.btn.s{background:#fff;border:1px solid var(--line);color:var(--ink)}.btn.d{background:#fff;border:1px solid var(--err);color:var(--err)}
table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:9px 8px;border-bottom:1px solid var(--line);vertical-align:top}th{font-size:12px;text-transform:uppercase;color:var(--mute);letter-spacing:.03em}
td img{width:52px;height:52px;object-fit:contain;border:1px solid var(--line);border-radius:8px;background:#fff}
.pill{display:inline-block;border-radius:999px;padding:1px 9px;font-size:12px;font-weight:700;background:#eee}.pill.new,.pill.pending{background:var(--y)}.pill.contacted,.pill.replied{background:#dbeafe}.pill.won,.pill.approved,.pill.active{background:#dcfce7}.pill.lost,.pill.hidden,.pill.suspended{background:#f3f4f6;color:var(--mute)}
.imgs{display:flex;gap:10px;flex-wrap:wrap}.imgs label{border:1px solid var(--line);border-radius:10px;padding:6px;background:#fff;font-size:12px;width:130px}.imgs img{width:116px;height:116px;object-fit:contain;display:block;margin-bottom:4px}
.tabs{display:flex;gap:8px;margin-bottom:14px;flex-wrap:wrap}.reply{background:#f0faf4;border:1px solid #cfe9da;border-radius:10px;padding:10px 12px;margin-top:8px}
@media(max-width:640px){.g2{grid-template-columns:1fr}.hide-m{display:none}}</style></head><body>';
}
function page_top(array $links, string $active): void {
  echo '<div class="top"><div class="in"><a class="home" href="/"><img src="/brand/mark-64.png" alt="">' . h(setting('market_name')) . '</a><nav>';
  foreach ($links as $k => [$label, $href]) echo '<a href="' . h($href) . '" class="' . ($k === $active ? 'on' : '') . '">' . $label . '</a>';
  echo '</nav></div></div><main>';
  if ($f = flash()) echo '<div class="flash ' . h($f[0]) . '">' . h($f[1]) . '</div>';
}
function page_end(): void { echo '</main></body></html>'; }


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

/* ---------- product form shared by the seller dashboard ---------- */
function product_from_post(?array $old, ?int $sellerId): array {
  $name = trim((string)($_POST['name'] ?? ''));
  $cat = (string)($_POST['cat'] ?? '');
  if ($name === '' || !isset(YM_CATS[$cat])) return [0, 0, 'Please give the product a name and a category.'];
  $sub = (string)($_POST['sub'] ?? '');
  if ($sub !== '' && !in_array($sub, YM_CATS[$cat][1], true)) $sub = '';
  $specs = [];
  foreach (preg_split('/\r?\n/', (string)($_POST['specs'] ?? '')) as $line) {
    if (strpos($line, ':') === false) continue;
    [$k, $v] = array_map('trim', explode(':', $line, 2));
    if ($k !== '' && $v !== '') $specs[mb_substr($k, 0, 60)] = mb_substr($v, 0, 200);
  }
  $priceRaw = preg_replace('/[^\d]/', '', (string)($_POST['price'] ?? ''));
  $price = $priceRaw === '' ? null : min(2000000000, (int)$priceRaw);
  $imgs = $old ? (json_decode($old['images'], true) ?: []) : [];
  $remove = array_map('strval', (array)($_POST['remove'] ?? []));
  $imgs = array_values(array_filter($imgs, fn($u) => !in_array($u, $remove, true)));
  foreach ($remove as $u) if (str_starts_with($u, '/uploads/') && !str_contains($u, '..') && $old && in_array($u, json_decode($old['images'], true) ?: [], true)) @unlink(YM_ROOT . $u);
  $files = $_FILES['photos'] ?? null; $bad = 0;
  if ($files && is_array($files['name'])) {
    for ($i = 0; $i < count($files['name']) && count($imgs) < 8; $i++) {
      if ($files['error'][$i] === UPLOAD_ERR_NO_FILE) continue;
      $u = save_image(['name' => $files['name'][$i], 'tmp_name' => $files['tmp_name'][$i], 'error' => $files['error'][$i]]);
      if ($u) $imgs[] = $u; else $bad++;
    }
  }
  $main = (string)($_POST['main'] ?? '');
  if ($main !== '' && in_array($main, $imgs, true)) { $imgs = array_values(array_diff($imgs, [$main])); array_unshift($imgs, $main); }
  $vals = [$name, $cat, $sub, mb_substr(trim((string)($_POST['description'] ?? '')), 0, 5000), json_encode($specs ?: new stdClass(), JSON_UNESCAPED_UNICODE),
    json_encode($imgs, JSON_UNESCAPED_SLASHES), $price, mb_substr(trim((string)($_POST['unit'] ?? '')), 0, 30),
    ($_POST['status'] ?? 'visible') === 'hidden' ? 'hidden' : 'visible', time()];
  if ($old) { q('UPDATE products SET name=?, cat=?, sub=?, description=?, specs=?, images=?, price=?, unit=?, status=?, updated=? WHERE id=?', [...$vals, $old['id']]); $id = (int)$old['id']; }
  else { q('INSERT INTO products (name, cat, sub, description, specs, images, price, unit, status, updated, created, seller_id, source) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)', [...$vals, time(), $sellerId, 'seller']); $id = (int)db()->lastInsertId(); }
  return [$id, $bad, ''];
}
function product_form(array $r, bool $featured = false): void {
  $specs = json_decode($r['specs'], true) ?: []; $ims = json_decode($r['images'], true) ?: [];
  echo '<div class="f"><label>Product name *</label><input name="name" value="' . h($r['name']) . '" required maxlength="160"></div>';
  echo '<div class="g2"><div class="f"><label>Category *</label><select name="cat" id="cat">';
  foreach (YM_CATS as $k => [$n]) echo '<option value="' . $k . '"' . ($r['cat'] === $k ? ' selected' : '') . '>' . h($n) . '</option>';
  echo '</select></div><div class="f"><label>Sub-category</label><select name="sub" id="sub" data-v="' . h($r['sub']) . '"></select></div></div>';
  echo '<div class="g2"><div class="f"><label>Price in ETB (leave empty for “Price on request”)</label><input name="price" inputmode="numeric" value="' . ($r['price'] === null ? '' : (int)$r['price']) . '" placeholder="e.g. 185000"></div>';
  echo '<div class="f"><label>Price per (optional)</label><input name="unit" value="' . h($r['unit']) . '" placeholder="e.g. piece, set, kg"></div></div>';
  echo '<div class="f"><label>Description</label><textarea name="description" rows="5">' . h($r['description']) . '</textarea></div>';
  echo '<div class="f"><label>Specifications: one per line, as <i>Name: value</i></label><textarea name="specs" rows="6" placeholder="Power: 2 kW&#10;Voltage: 220V">' . h(implode("\n", array_map(fn($k, $v) => "$k: $v", array_keys($specs), $specs))) . '</textarea></div>';
  echo '<div class="f"><label>Photos</label>';
  if ($ims) { echo '<div class="imgs">'; foreach ($ims as $i => $u) echo '<label><img src="' . h($u) . '" alt=""><input type="radio" name="main" value="' . h($u) . '"' . ($i === 0 ? ' checked' : '') . '> Main photo<br><input type="checkbox" name="remove[]" value="' . h($u) . '"> Remove</label>'; echo '</div>'; }
  echo '<p class="small muted">Add photos (JPG, PNG or WebP, up to 8). They are resized automatically. Use your own photos.</p><input type="file" name="photos[]" accept="image/jpeg,image/png,image/webp" multiple></div>';
  echo '<div class="f" style="max-width:280px"><label>Show on the market?</label><select name="status"><option value="visible">Visible</option><option value="hidden"' . ($r['status'] === 'hidden' ? ' selected' : '') . '>Hidden</option></select></div>';
  echo '<script>const SUBS=' . json_encode(array_map(fn($c) => $c[1], YM_CATS), JSON_UNESCAPED_UNICODE) . ';const cat=document.getElementById("cat"),sub=document.getElementById("sub");function fill(){const v=sub.dataset.v;sub.innerHTML=\'<option value="">—</option>\'+(SUBS[cat.value]||[]).map(s=>`<option ${s===v?"selected":""}>${s.replace(/&/g,"&amp;").replace(/</g,"&lt;")}</option>`).join("")}cat.addEventListener("change",()=>{sub.dataset.v="";fill()});fill();</script>';
}
