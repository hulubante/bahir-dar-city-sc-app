<?php
/* Bazargebeya market — admin panel */
define('YM', 1);
require dirname(__DIR__) . '/lib.php';

$https = (($_SERVER['HTTPS'] ?? '') !== '' && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
session_name('ymadmin');
session_set_cookie_params(['lifetime' => 0, 'path' => '/admin', 'httponly' => true, 'samesite' => 'Strict', 'secure' => $https]);
session_start();
header('X-Frame-Options: DENY');
header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: same-origin');
header("Content-Security-Policy: default-src 'self'; img-src 'self' https: data:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; frame-ancestors 'none'; form-action 'self'");

seed_products();
if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(16));
function csrf_field(): string { return '<input type="hidden" name="csrf" value="' . $_SESSION['csrf'] . '">'; }
function back(string $to, string $msg = '', string $kind = 'ok'): void { if ($msg) $_SESSION['flash'] = [$kind, $msg]; header('Location: ' . $to); exit; }
$me = !empty($_SESSION['uid']) ? one('SELECT * FROM users WHERE id=?', [(int)$_SESSION['uid']]) : null;
$hasUsers = (int)(one('SELECT COUNT(*) n FROM users')['n'] ?? 0) > 0;
$p = $_GET['p'] ?? 'home';
$codeFile = YM_PRIVATE . '/setup-code.txt';

/* ---------------- actions ---------------- */
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  if (!hash_equals($_SESSION['csrf'], (string)($_POST['csrf'] ?? ''))) back('?p=' . urlencode($p), 'The form expired. Please try again.', 'err');
  $do = $_POST['do'] ?? '';

  if ($do === 'setup' && !$hasUsers) {
    $code = is_file($codeFile) ? trim((string)file_get_contents($codeFile)) : '';
    $u = trim((string)($_POST['username'] ?? '')); $pw = (string)($_POST['password'] ?? '');
    if ($code === '' || !hash_equals($code, trim((string)($_POST['code'] ?? '')))) { sleep(2); back('?p=setup', 'The setup code is not correct.', 'err'); }
    if (!preg_match('/^[A-Za-z0-9_.-]{3,30}$/', $u)) back('?p=setup', 'Username: 3–30 letters, numbers, dots or dashes.', 'err');
    if (strlen($pw) < 10 || $pw !== ($_POST['password2'] ?? '')) back('?p=setup', 'Password must be at least 10 characters and both entries must match.', 'err');
    q('INSERT INTO users (username, pass, created) VALUES (?,?,?)', [$u, password_hash($pw, PASSWORD_DEFAULT), time()]);
    @unlink($codeFile);
    session_regenerate_id(true); $_SESSION['uid'] = (int)db()->lastInsertId();
    back('?p=home', 'Welcome! Your admin account is ready.');
  }

  if ($do === 'login') {
    $who = who_hash();
    $fails = (int)(one('SELECT COUNT(*) n FROM login_fail WHERE who=? AND at>?', [$who, time() - 900])['n'] ?? 0);
    if ($fails >= 8) back('?p=login', 'Too many wrong attempts. Wait 15 minutes and try again.', 'err');
    $u = one('SELECT * FROM users WHERE username=?', [trim((string)($_POST['username'] ?? ''))]);
    if (!$u || !password_verify((string)($_POST['password'] ?? ''), $u['pass'])) {
      q('INSERT INTO login_fail (who, at) VALUES (?,?)', [$who, time()]); sleep(1);
      back('?p=login', 'Wrong username or password.', 'err');
    }
    q('DELETE FROM login_fail WHERE who=?', [$who]);
    q('UPDATE users SET last_login=? WHERE id=?', [time(), $u['id']]);
    session_regenerate_id(true); $_SESSION['uid'] = (int)$u['id'];
    back('?p=home');
  }

  if (!$me) back('?p=login');

  if ($do === 'product_save') {
    $id = (int)($_POST['id'] ?? 0);
    $old = $id ? one('SELECT * FROM products WHERE id=?', [$id]) : null;
    if ($id && !$old) back('?p=products', 'That product no longer exists.', 'err');
    $name = trim((string)($_POST['name'] ?? ''));
    $cat = (string)($_POST['cat'] ?? '');
    if ($name === '' || !isset(YM_CATS[$cat])) back('?p=product' . ($id ? "&id=$id" : ''), 'Please give the product a name and a category.', 'err');
    $sub = (string)($_POST['sub'] ?? '');
    if ($sub !== '' && !in_array($sub, YM_CATS[$cat][1], true)) $sub = '';
    $specs = [];
    foreach (preg_split('/\r?\n/', (string)($_POST['specs'] ?? '')) as $line) {
      if (strpos($line, ':') === false) continue;
      [$k, $v] = array_map('trim', explode(':', $line, 2));
      if ($k !== '' && $v !== '') $specs[mb_substr($k, 0, 60)] = mb_substr($v, 0, 200);
    }
    $priceRaw = preg_replace('/[^\d]/', '', (string)($_POST['price'] ?? ''));
    $price = $priceRaw === '' ? null : (int)$priceRaw;
    $imgs = $old ? (json_decode($old['images'], true) ?: []) : [];
    $remove = array_map('strval', (array)($_POST['remove'] ?? []));
    $imgs = array_values(array_filter($imgs, fn($u) => !in_array($u, $remove, true)));
    foreach ($remove as $u) if (str_starts_with($u, '/uploads/') && !str_contains($u, '..')) @unlink(YM_ROOT . $u);
    $files = $_FILES['photos'] ?? null; $bad = 0;
    if ($files && is_array($files['name'])) {
      for ($i = 0; $i < count($files['name']) && count($imgs) < 12; $i++) {
        if ($files['error'][$i] === UPLOAD_ERR_NO_FILE) continue;
        $u = save_image(['name' => $files['name'][$i], 'tmp_name' => $files['tmp_name'][$i], 'error' => $files['error'][$i]]);
        if ($u) $imgs[] = $u; else $bad++;
      }
    }
    $main = (string)($_POST['main'] ?? '');
    if ($main !== '' && in_array($main, $imgs, true)) { $imgs = array_values(array_diff($imgs, [$main])); array_unshift($imgs, $main); }
    $vals = [$name, $cat, $sub, trim((string)($_POST['description'] ?? '')), json_encode($specs ?: new stdClass(), JSON_UNESCAPED_UNICODE),
      json_encode($imgs, JSON_UNESCAPED_SLASHES), $price, mb_substr(trim((string)($_POST['unit'] ?? '')), 0, 30),
      !empty($_POST['featured']) ? 1 : 0, ($_POST['status'] ?? 'visible') === 'hidden' ? 'hidden' : 'visible', (int)($_POST['sort'] ?? 0), time()];
    if ($id) q('UPDATE products SET name=?, cat=?, sub=?, description=?, specs=?, images=?, price=?, unit=?, featured=?, status=?, sort=?, updated=? WHERE id=?', [...$vals, $id]);
    else { q('INSERT INTO products (name, cat, sub, description, specs, images, price, unit, featured, status, sort, updated, created) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)', [...$vals, time()]); $id = (int)db()->lastInsertId(); }
    back("?p=product&id=$id", 'Product saved.' . ($bad ? " $bad photo(s) could not be read and were skipped (use JPG, PNG or WebP)." : ''), $bad ? 'err' : 'ok');
  }

  if ($do === 'product_delete') {
    $id = (int)($_POST['id'] ?? 0);
    $old = one('SELECT * FROM products WHERE id=?', [$id]);
    if ($old) {
      foreach ((json_decode($old['images'], true) ?: []) as $u) if (str_starts_with($u, '/uploads/') && !str_contains($u, '..')) @unlink(YM_ROOT . $u);
      q('DELETE FROM products WHERE id=?', [$id]);
    }
    back('?p=products', 'Product deleted.');
  }

  if ($do === 'quote_update') {
    $id = (int)($_POST['id'] ?? 0);
    $st = in_array($_POST['status'] ?? '', ['new', 'contacted', 'won', 'lost'], true) ? $_POST['status'] : 'new';
    q('UPDATE quotes SET status=?, admin_note=? WHERE id=?', [$st, mb_substr(trim((string)($_POST['admin_note'] ?? '')), 0, 2000), $id]);
    back("?p=quote&id=$id", 'Saved.');
  }

  if ($do === 'settings') {
    foreach (array_keys(YM_DEFAULTS) as $k) {
      $v = trim((string)($_POST[$k] ?? ''));
      if ($k === 'whatsapp') $v = preg_replace('/\D/', '', $v);
      if ($k === 'whatsapp' && str_starts_with($v, '0')) $v = '251' . substr($v, 1);
      if ($k === 'brand' && !in_array($v, ['green', 'blue'], true)) $v = 'green';
      setting_set($k, mb_substr($v, 0, 300));
    }
    back('?p=settings', 'Settings saved. The market shows them straight away.');
  }

  if ($do === 'password') {
    if (!password_verify((string)($_POST['current'] ?? ''), $me['pass'])) back('?p=me', 'Your current password is not correct.', 'err');
    $pw = (string)($_POST['password'] ?? '');
    if (strlen($pw) < 10 || $pw !== ($_POST['password2'] ?? '')) back('?p=me', 'New password: at least 10 characters, both entries must match.', 'err');
    q('UPDATE users SET pass=? WHERE id=?', [password_hash($pw, PASSWORD_DEFAULT), $me['id']]);
    session_regenerate_id(true);
    back('?p=me', 'Password changed.');
  }

  if ($do === 'account_status') {
    $id = (int)($_POST['id'] ?? 0); $st = (string)($_POST['status'] ?? '');
    $a = one('SELECT * FROM accounts WHERE id=?', [$id]);
    if ($a && in_array($st, $a['role'] === 'seller' ? ['pending', 'approved', 'suspended'] : ['active', 'suspended'], true)) q('UPDATE accounts SET status=?, admin_note=? WHERE id=?', [$st, mb_substr(trim((string)($_POST['admin_note'] ?? '')), 0, 1000), $id]);
    back('?p=account&id=' . $id, 'Saved.' . ($st === 'approved' ? ' The seller’s visible products are now on the market.' : ''));
  }

  if ($do === 'account_reset') {
    $id = (int)($_POST['id'] ?? 0);
    if (one('SELECT id FROM accounts WHERE id=?', [$id])) {
      $tmp = substr(str_replace(['+', '/', '='], '', base64_encode(random_bytes(9))), 0, 10);
      q('UPDATE accounts SET pass=? WHERE id=?', [password_hash($tmp, PASSWORD_DEFAULT), $id]);
      back('?p=account&id=' . $id, 'New temporary password: ' . $tmp . ' (give it to the account owner privately; ask them to change it after signing in).');
    }
    back('?p=sellers');
  }

  if ($do === 'logout') { $_SESSION = []; session_destroy(); back('?p=login', 'You are signed out.'); }
  back('?p=home');
}

/* ---------------- pages ---------------- */
if (!$hasUsers) $p = 'setup';
elseif (!$me && $p !== 'login') $p = 'login';
$flash = $_SESSION['flash'] ?? null; unset($_SESSION['flash']);
$newQ = $me ? (int)(one("SELECT COUNT(*) n FROM quotes WHERE status='new' AND seller_id IS NULL")['n'] ?? 0) : 0;
$pendS = $me ? (int)(one("SELECT COUNT(*) n FROM accounts WHERE role='seller' AND status='pending'")['n'] ?? 0) : 0;
$sellerName = function ($sid) { static $c = []; if (!$sid) return setting('seller_name') . ' (market)'; if (!isset($c[$sid])) { $a = one('SELECT business, name FROM accounts WHERE id=?', [$sid]); $c[$sid] = $a ? ($a['business'] ?: $a['name']) : '—'; } return $c[$sid]; };
$fmt = fn($n) => 'ETB ' . number_format((int)$n);
$img = fn($u) => str_starts_with((string)$u, '/') ? $u : $u;
?><!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex">
<title><?= h(setting('market_name')) ?> · Admin</title>
<link rel="icon" type="image/png" href="/brand/favicon.png">
<style>
:root{--g:#05572e;--gd:#05572e;--y:#ffc93c;--ink:#17171a;--mute:#62626a;--line:#e4e4e0;--bg:#f4f4f2;--err:#c4281f}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
a{color:var(--gd)}button,input,select,textarea{font:inherit}
.top{background:var(--g);color:#fff;position:relative}
.top::after{content:"";position:absolute;left:0;right:0;bottom:-8px;height:8px;background:repeating-linear-gradient(90deg,var(--g) 0 7px,var(--y) 7px 14px,#fffdf5 14px 21px,var(--ink) 21px 24px,#fffdf5 24px 28px)}
.top .in{max-width:1200px;margin:0 auto;padding:10px 16px;display:flex;align-items:center;gap:14px;flex-wrap:wrap}
.top b{font-size:18px}.top nav{display:flex;gap:4px;flex-wrap:wrap;flex:1}
.top nav a{color:#fff;text-decoration:none;padding:8px 12px;border-radius:8px;font-weight:600}
.top nav a.on,.top nav a:hover{background:rgba(255,255,255,.16)}
.badge{background:var(--y);color:var(--ink);border-radius:999px;padding:0 7px;font-size:12px;font-weight:800;margin-left:4px}
.top form button{background:transparent;color:#fff;border:1px solid rgba(255,255,255,.4);border-radius:8px;padding:6px 12px;cursor:pointer}
main{max-width:1200px;margin:0 auto;padding:28px 16px 60px}
h1{font-size:24px;margin:0 0 16px}
.card{background:#fff;border:1px solid var(--line);border-radius:12px;padding:18px;margin-bottom:16px}
.kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:12px;margin-bottom:16px}
.kpi{background:#fff;border:1px solid var(--line);border-radius:12px;padding:14px}.kpi b{display:block;font-size:26px}.kpi span{color:var(--mute);font-size:13px}
.flash{border-radius:10px;padding:10px 14px;margin-bottom:16px;font-weight:600}.flash.ok{background:#e8f7ef;color:#0a5c33}.flash.err{background:#fdecea;color:#8a1c14}
table{width:100%;border-collapse:collapse}th,td{text-align:left;padding:9px 8px;border-bottom:1px solid var(--line);vertical-align:middle}th{font-size:12px;text-transform:uppercase;color:var(--mute);letter-spacing:.03em}
td img{width:52px;height:52px;object-fit:contain;background:#fff;border:1px solid var(--line);border-radius:8px}
.muted{color:var(--mute)}.small{font-size:13px}
.btn{display:inline-block;border:0;border-radius:999px;padding:9px 18px;font-weight:700;cursor:pointer;text-decoration:none;background:var(--y);color:var(--ink)}
.btn.g{background:var(--g);color:#fff}.btn.s{background:#fff;border:1px solid var(--line);color:var(--ink)}.btn.d{background:#fff;border:1px solid var(--err);color:var(--err)}
.f{margin-bottom:14px}.f label{display:block;font-weight:700;font-size:13px;margin-bottom:5px}
.f input[type=text],.f input[type=password],.f input[type=number],.f input:not([type]),.f select,.f textarea{width:100%;border:1px solid var(--line);border-radius:10px;padding:9px 12px;background:#fff}
.g2{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:0 16px}
.pill{display:inline-block;border-radius:999px;padding:1px 9px;font-size:12px;font-weight:700;background:#eee}
.pill.new{background:var(--y)}.pill.contacted{background:#dbeafe}.pill.won{background:#dcfce7}.pill.lost{background:#f3f4f6;color:var(--mute)}.pill.hidden{background:#f3f4f6;color:var(--mute)}
.imgs{display:flex;gap:10px;flex-wrap:wrap}.imgs label{border:1px solid var(--line);border-radius:10px;padding:6px;background:#fff;font-size:12px;width:130px}
.imgs img{width:116px;height:116px;object-fit:contain;display:block;margin-bottom:4px}
.bar{display:flex;gap:10px;align-items:center;flex-wrap:wrap;margin-bottom:12px}
.bar input,.bar select{border:1px solid var(--line);border-radius:10px;padding:8px 12px;background:#fff}
.login{max-width:380px;margin:60px auto}
@media(max-width:700px){.g2{grid-template-columns:1fr}.hide-m{display:none}}
</style></head><body>
<?php if ($me): ?>
<div class="top"><div class="in"><b style="display:flex;align-items:center;gap:8px"><img src="/brand/mark-64.png" width="32" height="32" alt="" style="background:#fff;border-radius:8px"><?= h(setting('market_name')) ?></b>
<nav><?php foreach (['home' => 'Dashboard', 'products' => 'Products', 'quotes' => 'Quote requests', 'sellers' => 'Sellers', 'buyers' => 'Buyers', 'settings' => 'Settings', 'me' => 'My login'] as $k => $l): ?>
<a href="?p=<?= $k ?>" class="<?= ($p === $k || ($p === 'product' && $k === 'products') || ($p === 'quote' && $k === 'quotes') || ($p === 'account' && $k === 'sellers')) ? 'on' : '' ?>"><?= $l ?><?= $k === 'quotes' && $newQ ? '<span class="badge">' . $newQ . '</span>' : '' ?><?= $k === 'sellers' && $pendS ? '<span class="badge">' . $pendS . '</span>' : '' ?></a><?php endforeach ?>
<a href="/" target="_blank">View market ↗</a></nav>
<form method="post"><?= csrf_field() ?><input type="hidden" name="do" value="logout"><button>Sign out</button></form></div></div>
<?php endif ?>
<main>
<?php if ($flash): ?><div class="flash <?= h($flash[0]) ?>"><?= h($flash[1]) ?></div><?php endif ?>
<?php switch ($p):

case 'setup': ?>
<div class="login card"><h1>Set up your admin account</h1>
<p class="small muted">Enter the setup code you were given, then choose your own username and password. Only you will know the password.</p>
<form method="post" autocomplete="off"><?= csrf_field() ?><input type="hidden" name="do" value="setup">
<div class="f"><label>Setup code</label><input name="code" required></div>
<div class="f"><label>Username</label><input name="username" required pattern="[A-Za-z0-9_.\-]{3,30}"></div>
<div class="f"><label>Password (at least 10 characters)</label><input type="password" name="password" minlength="10" required autocomplete="new-password"></div>
<div class="f"><label>Password again</label><input type="password" name="password2" minlength="10" required autocomplete="new-password"></div>
<button class="btn g">Create account</button></form></div>
<?php break;

case 'login': ?>
<div class="login card"><h1><?= h(setting('market_name')) ?> admin</h1>
<form method="post"><?= csrf_field() ?><input type="hidden" name="do" value="login">
<div class="f"><label>Username</label><input name="username" required autocomplete="username"></div>
<div class="f"><label>Password</label><input type="password" name="password" required autocomplete="current-password"></div>
<button class="btn g">Sign in</button></form></div>
<?php break;

case 'home':
  $np = (int)one("SELECT COUNT(*) n FROM products")['n']; $nv = (int)one("SELECT COUNT(*) n FROM products WHERE status='visible'")['n'];
  $npr = (int)one("SELECT COUNT(*) n FROM products WHERE price IS NOT NULL")['n']; $nq = (int)one("SELECT COUNT(*) n FROM quotes WHERE created>?", [time() - 30 * 86400])['n']; ?>
<h1>Dashboard</h1>
<div class="kpis"><div class="kpi"><b><?= $nv ?></b><span>Products on the market (<?= $np - $nv ?> hidden)</span></div>
<div class="kpi"><b><?= $npr ?></b><span>Products with a price</span></div>
<div class="kpi"><b><?= $newQ ?></b><span>New quote requests</span></div>
<div class="kpi"><b><?= $nq ?></b><span>Quote requests, last 30 days</span></div>
<div class="kpi"><b><?= $pendS ?></b><span><a href="?p=sellers&st=pending">Sellers waiting for approval</a></span></div></div>
<div class="card"><h2 style="margin-top:0;font-size:18px">Latest quote requests</h2>
<?php $qs = all('SELECT * FROM quotes ORDER BY id DESC LIMIT 8'); if (!$qs): ?><p class="muted">No quote requests yet. They appear here when a customer presses “Send quote request”.</p><?php else: ?>
<table><tr><th>When</th><th>Customer</th><th class="hide-m">Items</th><th>Status</th></tr>
<?php foreach ($qs as $r): $it = json_decode($r['items'], true) ?: []; ?><tr><td><a href="?p=quote&id=<?= $r['id'] ?>"><?= date('j M H:i', $r['created']) ?></a></td><td><?= h($r['name']) ?><div class="small muted"><?= h($r['phone']) ?></div></td>
<td class="hide-m small"><?= h(implode(', ', array_map(fn($x) => $x['name'] . ' × ' . $x['qty'], $it))) ?></td><td><span class="pill <?= h($r['status']) ?>"><?= h($r['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<div class="card"><a class="btn g" href="?p=product">+ Add a product</a> <a class="btn s" href="?p=settings">Contact & WhatsApp settings</a></div>
<?php break;

case 'products':
  $s = trim((string)($_GET['s'] ?? '')); $fc = (string)($_GET['cat'] ?? '');
  $w = []; $a = [];
  if ($s !== '') { $w[] = '(name LIKE ? OR description LIKE ?)'; $a[] = "%$s%"; $a[] = "%$s%"; }
  if (isset(YM_CATS[$fc])) { $w[] = 'cat=?'; $a[] = $fc; }
  $rows = all('SELECT * FROM products' . ($w ? ' WHERE ' . implode(' AND ', $w) : '') . ' ORDER BY featured DESC, sort, id', $a); ?>
<h1>Products <span class="muted small">(<?= count($rows) ?>)</span></h1>
<form class="bar" method="get"><input type="hidden" name="p" value="products"><input name="s" value="<?= h($s) ?>" placeholder="Search products">
<select name="cat"><option value="">All categories</option><?php foreach (YM_CATS as $k => [$n]): ?><option value="<?= $k ?>" <?= $fc === $k ? 'selected' : '' ?>><?= h($n) ?></option><?php endforeach ?></select>
<button class="btn s">Filter</button><a class="btn g" href="?p=product">+ Add product</a></form>
<div class="card" style="padding:0 8px"><table><tr><th></th><th>Product</th><th class="hide-m">Category</th><th class="hide-m">Seller</th><th>Price</th><th>Status</th></tr>
<?php foreach ($rows as $r): $im = json_decode($r['images'], true) ?: []; ?><tr>
<td><?php if ($im): ?><img src="<?= h($im[0]) ?>" alt="" loading="lazy"><?php endif ?></td>
<td><a href="?p=product&id=<?= $r['id'] ?>"><b><?= h($r['name']) ?></b></a><?= $r['featured'] ? ' ⭐' : '' ?></td>
<td class="hide-m small"><?= h(YM_CATS[$r['cat']][0] ?? $r['cat']) ?><div class="muted"><?= h($r['sub']) ?></div></td>
<td class="hide-m small"><?= h($sellerName($r['seller_id'])) ?></td>
<td><?= $r['price'] === null ? '<span class="muted small">On request</span>' : $fmt($r['price']) ?></td>
<td><span class="pill <?= h($r['status']) ?>"><?= $r['status'] === 'hidden' ? 'Hidden' : 'Visible' ?></span></td></tr><?php endforeach ?>
</table></div>
<?php break;

case 'product':
  $id = (int)($_GET['id'] ?? 0); $r = $id ? one('SELECT * FROM products WHERE id=?', [$id]) : null;
  if ($id && !$r) { echo '<p>Product not found.</p>'; break; }
  $r = $r ?: ['id' => 0, 'name' => '', 'cat' => 'equip', 'sub' => '', 'description' => '', 'specs' => '{}', 'images' => '[]', 'price' => null, 'unit' => '', 'featured' => 0, 'status' => 'visible', 'sort' => 0];
  $specs = json_decode($r['specs'], true) ?: []; $ims = json_decode($r['images'], true) ?: []; ?>
<h1><?= $r['id'] ? 'Edit product' : 'Add a product' ?></h1>
<p class="muted small">Seller: <b><?= h($sellerName($r['seller_id'] ?? null)) ?></b><?= !empty($r['seller_id']) ? ' · <a href="?p=account&id=' . (int)$r['seller_id'] . '">seller details</a>' : '' ?></p>
<form method="post" enctype="multipart/form-data" class="card"><?= csrf_field() ?><input type="hidden" name="do" value="product_save"><input type="hidden" name="id" value="<?= (int)$r['id'] ?>">
<div class="f"><label>Product name *</label><input name="name" value="<?= h($r['name']) ?>" required maxlength="160"></div>
<div class="g2"><div class="f"><label>Category *</label><select name="cat" id="cat"><?php foreach (YM_CATS as $k => [$n]): ?><option value="<?= $k ?>" <?= $r['cat'] === $k ? 'selected' : '' ?>><?= h($n) ?></option><?php endforeach ?></select></div>
<div class="f"><label>Sub-category</label><select name="sub" id="sub" data-v="<?= h($r['sub']) ?>"></select></div></div>
<div class="g2"><div class="f"><label>Price in ETB (leave empty for “Price on request”)</label><input name="price" inputmode="numeric" value="<?= $r['price'] === null ? '' : (int)$r['price'] ?>" placeholder="e.g. 185000"></div>
<div class="f"><label>Price per (optional)</label><input name="unit" value="<?= h($r['unit']) ?>" placeholder="e.g. piece, set, kg"></div></div>
<div class="f"><label>Description</label><textarea name="description" rows="5"><?= h($r['description']) ?></textarea></div>
<div class="f"><label>Specifications: one per line, as <i>Name: value</i></label><textarea name="specs" rows="7" placeholder="Power: 19.5 kW&#10;Voltage: 380V / 50Hz"><?= h(implode("\n", array_map(fn($k, $v) => "$k: $v", array_keys($specs), $specs))) ?></textarea></div>
<div class="f"><label>Photos</label>
<?php if ($ims): ?><div class="imgs"><?php foreach ($ims as $i => $u): ?><label><img src="<?= h($u) ?>" alt=""><input type="radio" name="main" value="<?= h($u) ?>" <?= $i === 0 ? 'checked' : '' ?>> Main photo<br><input type="checkbox" name="remove[]" value="<?= h($u) ?>"> Remove</label><?php endforeach ?></div><?php endif ?>
<p class="small muted">Add photos (JPG, PNG or WebP, up to 12 in total). They are resized automatically.</p><input type="file" name="photos[]" accept="image/jpeg,image/png,image/webp" multiple></div>
<div class="g2"><div class="f"><label>Show on the market?</label><select name="status"><option value="visible">Visible</option><option value="hidden" <?= $r['status'] === 'hidden' ? 'selected' : '' ?>>Hidden</option></select></div>
<div class="f"><label>Order (lower shows first)</label><input type="number" name="sort" value="<?= (int)$r['sort'] ?>"></div></div>
<div class="f"><label style="font-weight:600"><input type="checkbox" name="featured" value="1" <?= $r['featured'] ? 'checked' : '' ?>> ⭐ Featured (shown first, with a “Featured” tag)</label></div>
<button class="btn g">Save product</button> <a class="btn s" href="?p=products">Back to list</a></form>
<?php if ($r['id']): ?><form method="post" onsubmit="return confirm('Delete this product and its uploaded photos? This cannot be undone.')"><?= csrf_field() ?><input type="hidden" name="do" value="product_delete"><input type="hidden" name="id" value="<?= (int)$r['id'] ?>"><button class="btn d">Delete product</button></form><?php endif ?>
<script>
const SUBS=<?= json_encode(array_map(fn($c) => $c[1], YM_CATS), JSON_UNESCAPED_UNICODE) ?>;
const cat=document.getElementById('cat'),sub=document.getElementById('sub');
function fill(){const v=sub.dataset.v;sub.innerHTML='<option value="">—</option>'+(SUBS[cat.value]||[]).map(s=>`<option ${s===v?'selected':''}>${s.replace(/&/g,'&amp;').replace(/</g,'&lt;')}</option>`).join('')}
cat.addEventListener('change',()=>{sub.dataset.v='';fill()});fill();
</script>
<?php break;

case 'quotes':
  $f = in_array($_GET['st'] ?? '', ['new', 'contacted', 'won', 'lost'], true) ? $_GET['st'] : '';
  $rows = all('SELECT * FROM quotes' . ($f ? ' WHERE status=?' : '') . ' ORDER BY id DESC LIMIT 300', $f ? [$f] : []); ?>
<p class="small muted">All requests on the market. Requests for registered sellers' products also go to that seller's dashboard and WhatsApp; the “New” badge counts only requests for the market's own products.</p>
<h1>Quote requests</h1>
<div class="bar"><?php foreach (['' => 'All', 'new' => 'New', 'contacted' => 'Contacted', 'won' => 'Won', 'lost' => 'Lost'] as $k => $l): ?><a class="btn <?= $f === $k ? 'g' : 's' ?>" href="?p=quotes&st=<?= $k ?>"><?= $l ?></a><?php endforeach ?></div>
<div class="card" style="padding:0 8px"><?php if (!$rows): ?><p class="muted" style="padding:10px">No requests here yet.</p><?php else: ?>
<table><tr><th>#</th><th>When</th><th>Customer</th><th class="hide-m">Items</th><th class="hide-m">Seller</th><th>Status</th></tr>
<?php foreach ($rows as $r): $it = json_decode($r['items'], true) ?: []; ?><tr><td><a href="?p=quote&id=<?= $r['id'] ?>">#<?= $r['id'] ?></a></td><td class="small"><?= date('j M Y H:i', $r['created']) ?></td>
<td><?= h($r['name']) ?><?= $r['company'] ? ' <span class="muted small">· ' . h($r['company']) . '</span>' : '' ?><div class="small muted"><?= h($r['phone']) ?> · <?= h($r['city']) ?></div></td>
<td class="hide-m small"><?= h(implode(', ', array_map(fn($x) => $x['name'] . ' × ' . $x['qty'], $it))) ?></td><td class="hide-m small"><?= h($sellerName($r['seller_id'])) ?></td><td><span class="pill <?= h($r['status']) ?>"><?= h($r['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<?php break;

case 'quote':
  $r = one('SELECT * FROM quotes WHERE id=?', [(int)($_GET['id'] ?? 0)]);
  if (!$r) { echo '<p>Request not found.</p>'; break; }
  $it = json_decode($r['items'], true) ?: [];
  $tel = preg_replace('/\D/', '', $r['phone']); $wa = str_starts_with($tel, '0') ? '251' . substr($tel, 1) : $tel; ?>
<h1>Quote request #<?= $r['id'] ?> <span class="pill <?= h($r['status']) ?>"><?= h($r['status']) ?></span></h1>
<div class="card"><table>
<tr><th>Received</th><td><?= date('l j F Y, H:i', $r['created']) ?></td></tr>
<tr><th>Seller</th><td><?= h($sellerName($r['seller_id'])) ?><?= $r['buyer_id'] ? ' · <span class="pill won">registered buyer</span>' : '' ?></td></tr>
<?php if ($r['reply'] !== ''): ?><tr><th>Seller's reply</th><td><?= $r['reply_total'] !== null ? '<b>' . $fmt($r['reply_total']) . '</b> · ' : '' ?><?= nl2br(h($r['reply'])) ?></td></tr><?php endif ?>
<tr><th>Customer</th><td><b><?= h($r['name']) ?></b><?= $r['company'] ? ' · ' . h($r['company']) : '' ?></td></tr>
<tr><th>Phone</th><td><?= h($r['phone']) ?> · <a href="tel:+<?= h($wa) ?>">Call</a> · <a href="https://wa.me/<?= h($wa) ?>" target="_blank" rel="noopener">WhatsApp</a></td></tr>
<?php if ($r['email']): ?><tr><th>Email</th><td><a href="mailto:<?= h($r['email']) ?>"><?= h($r['email']) ?></a></td></tr><?php endif ?>
<tr><th>Location</th><td><?= h(trim($r['location'] . ', ' . $r['city'] . ', ' . $r['country'], ', ')) ?><?php if ($r['lat'] !== null): ?> · <a href="https://maps.google.com/?q=<?= (float)$r['lat'] ?>,<?= (float)$r['lng'] ?>" target="_blank" rel="noopener">Open map</a><?php endif ?></td></tr>
<?php if ($r['deliver_to']): ?><tr><th>Deliver to</th><td><?= h($r['deliver_to']) ?></td></tr><?php endif ?>
<tr><th>Preferred payment</th><td><?= h($r['payment']) ?></td></tr>
<?php if ($r['notes']): ?><tr><th>Notes</th><td><?= nl2br(h($r['notes'])) ?></td></tr><?php endif ?>
</table></div>
<div class="card"><h2 style="margin-top:0;font-size:18px">Items</h2><table><tr><th>Product</th><th>Qty</th><th>List price</th></tr>
<?php foreach ($it as $x): ?><tr><td><a href="?p=product&id=<?= (int)$x['id'] ?>"><?= h($x['name']) ?></a></td><td><?= (int)$x['qty'] ?></td><td><?= $x['price'] === null ? '<span class="muted">On request</span>' : $fmt($x['price']) ?></td></tr><?php endforeach ?></table></div>
<form method="post" class="card"><?= csrf_field() ?><input type="hidden" name="do" value="quote_update"><input type="hidden" name="id" value="<?= $r['id'] ?>">
<div class="g2"><div class="f"><label>Status</label><select name="status"><?php foreach (['new' => 'New', 'contacted' => 'Contacted', 'won' => 'Won (sold)', 'lost' => 'Lost'] as $k => $l): ?><option value="<?= $k ?>" <?= $r['status'] === $k ? 'selected' : '' ?>><?= $l ?></option><?php endforeach ?></select></div></div>
<div class="f"><label>Your notes (only you see these)</label><textarea name="admin_note" rows="3"><?= h($r['admin_note']) ?></textarea></div>
<button class="btn g">Save</button> <a class="btn s" href="?p=quotes">Back</a></form>
<?php break;

case 'sellers':
case 'buyers':
  $role = $p === 'sellers' ? 'seller' : 'buyer';
  $f = (string)($_GET['st'] ?? ''); $ok = $role === 'seller' ? ['pending', 'approved', 'suspended'] : ['active', 'suspended'];
  $useF = in_array($f, $ok, true);
  $rows = all('SELECT a.*, (SELECT COUNT(*) FROM products WHERE seller_id=a.id) np, (SELECT COUNT(*) FROM quotes WHERE ' . ($role === 'seller' ? 'seller_id' : 'buyer_id') . "=a.id) nq FROM accounts a WHERE role=?" . ($useF ? ' AND status=?' : '') . " ORDER BY (status='pending') DESC, id DESC", $useF ? [$role, $f] : [$role]); ?>
<h1><?= $role === 'seller' ? 'Sellers' : 'Buyers' ?> <span class="muted small">(<?= count($rows) ?>)</span></h1>
<?php if ($role === 'seller'): ?><p class="small muted">New sellers register at <a href="/seller/?p=register" target="_blank">/seller</a>. Their products appear on the market only after you approve them.</p><?php endif ?>
<div class="bar"><a class="btn <?= $f === '' ? 'g' : 's' ?>" href="?p=<?= $p ?>">All</a><?php foreach ($ok as $k): ?><a class="btn <?= $f === $k ? 'g' : 's' ?>" href="?p=<?= $p ?>&st=<?= $k ?>"><?= ucfirst($k) ?></a><?php endforeach ?></div>
<div class="card" style="padding:0 8px"><?php if (!$rows): ?><p class="muted" style="padding:10px">None yet.</p><?php else: ?><table><tr><th><?= $role === 'seller' ? 'Business' : 'Name' ?></th><th>Phone</th><th class="hide-m">City</th><th><?= $role === 'seller' ? 'Products' : 'Requests' ?></th><th class="hide-m">Joined</th><th>Status</th></tr>
<?php foreach ($rows as $a): $cls = in_array($a['status'], ['approved', 'active'], true) ? 'won' : ($a['status'] === 'pending' ? 'new' : 'lost'); ?><tr><td><a href="?p=account&id=<?= $a['id'] ?>"><b><?= h($a['business'] ?: $a['name']) ?></b></a><?= $role === 'seller' && $a['business'] ? '<div class="small muted">' . h($a['name']) . '</div>' : '' ?></td><td class="small"><?= h($a['phone']) ?></td><td class="hide-m small"><?= h($a['city']) ?></td>
<td><?= (int)($role === 'seller' ? $a['np'] : $a['nq']) ?></td><td class="hide-m small"><?= date('j M Y', $a['created']) ?></td><td><span class="pill <?= $cls ?>"><?= h($a['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<?php break;

case 'account':
  $a = one('SELECT * FROM accounts WHERE id=?', [(int)($_GET['id'] ?? 0)]);
  if (!$a) { echo '<p>Account not found.</p>'; break; }
  $isS = $a['role'] === 'seller';
  $prods = $isS ? all('SELECT id, name, status, price FROM products WHERE seller_id=? ORDER BY id DESC LIMIT 50', [$a['id']]) : [];
  $qs = all('SELECT id, created, status, items FROM quotes WHERE ' . ($isS ? 'seller_id' : 'buyer_id') . '=? ORDER BY id DESC LIMIT 20', [$a['id']]); ?>
<h1><?= h($a['business'] ?: $a['name']) ?> <span class="muted small"><?= $isS ? 'seller' : 'buyer' ?></span></h1>
<div class="card"><table>
<?php if ($isS): ?><tr><th>Business</th><td><?= h($a['business']) ?></td></tr><?php endif ?>
<tr><th>Name</th><td><?= h($a['name']) ?></td></tr>
<tr><th>Phone</th><td><?= h($a['phone']) ?> · <a href="tel:+<?= h(wa_number($a['phone'])) ?>">Call</a> · <a href="https://wa.me/<?= h(wa_number($a['phone'])) ?>" target="_blank" rel="noopener">WhatsApp</a></td></tr>
<?php if ($isS): ?><tr><th>WhatsApp for requests</th><td><?= h($a['whatsapp']) ?></td></tr><?php endif ?>
<?php if ($a['email']): ?><tr><th>Email</th><td><?= h($a['email']) ?></td></tr><?php endif ?>
<tr><th>City / address</th><td><?= h(trim($a['city'] . ' · ' . $a['address'], ' ·')) ?></td></tr>
<?php if ($a['about']): ?><tr><th>About</th><td><?= nl2br(h($a['about'])) ?></td></tr><?php endif ?>
<tr><th>Joined</th><td><?= date('j M Y H:i', $a['created']) ?><?= $a['last_login'] ? ' · last sign-in ' . date('j M Y H:i', $a['last_login']) : '' ?></td></tr></table></div>
<form method="post" class="card"><?= csrf_field() ?><input type="hidden" name="do" value="account_status"><input type="hidden" name="id" value="<?= $a['id'] ?>">
<h2 style="margin-top:0;font-size:18px">Status</h2>
<?php if ($isS): ?><p class="small muted">Approve only businesses you have checked (for example by calling them). Approved sellers' visible products show on the market; suspending hides them all.</p><?php endif ?>
<div class="f" style="max-width:280px"><select name="status"><?php foreach ($isS ? ['pending' => 'Pending (not on the market)', 'approved' => 'Approved', 'suspended' => 'Suspended'] : ['active' => 'Active', 'suspended' => 'Suspended'] as $k => $l): ?><option value="<?= $k ?>" <?= $a['status'] === $k ? 'selected' : '' ?>><?= $l ?></option><?php endforeach ?></select></div>
<div class="f"><label>Private note</label><textarea name="admin_note" rows="2"><?= h($a['admin_note']) ?></textarea></div>
<button class="btn g">Save</button></form>
<?php if ($isS): ?><div class="card"><h2 style="margin-top:0;font-size:18px">Products (<?= count($prods) ?>)</h2><?php if (!$prods): ?><p class="muted">No products yet.</p><?php else: ?><table><?php foreach ($prods as $x): ?><tr><td><a href="?p=product&id=<?= $x['id'] ?>"><?= h($x['name']) ?></a></td><td><?= $x['price'] === null ? '<span class="muted small">On request</span>' : $fmt($x['price']) ?></td><td><span class="pill <?= h($x['status']) ?>"><?= h($x['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div><?php endif ?>
<div class="card"><h2 style="margin-top:0;font-size:18px">Quote requests</h2><?php if (!$qs): ?><p class="muted">None yet.</p><?php else: ?><table><?php foreach ($qs as $x): $it = json_decode($x['items'], true) ?: []; ?><tr><td><a href="?p=quote&id=<?= $x['id'] ?>">#<?= $x['id'] ?></a></td><td class="small"><?= date('j M Y', $x['created']) ?></td><td class="small"><?= h(implode(', ', array_map(fn($i) => $i['name'] . ' × ' . $i['qty'], $it))) ?></td><td><span class="pill <?= h($x['status']) ?>"><?= h($x['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<form method="post" class="card" onsubmit="return confirm('Create a new temporary password for this account? Their current password will stop working.')"><?= csrf_field() ?><input type="hidden" name="do" value="account_reset"><input type="hidden" name="id" value="<?= $a['id'] ?>">
<h2 style="margin-top:0;font-size:18px">Forgotten password</h2><p class="small muted">Only do this after confirming it is really the owner (e.g. they call from the account's phone number).</p><button class="btn s">Create a temporary password</button></form>
<?php break;

case 'settings': ?>
<h1>Settings</h1>
<form method="post" class="card"><?= csrf_field() ?><input type="hidden" name="do" value="settings">
<div class="g2"><div class="f"><label>Market name</label><input name="market_name" value="<?= h(setting('market_name')) ?>"></div>
<div class="f"><label>Seller shown on products</label><input name="seller_name" value="<?= h(setting('seller_name')) ?>"></div></div>
<div class="g2"><div class="f"><label>WhatsApp number for quote requests</label><input name="whatsapp" value="<?= h(setting('whatsapp')) ?>" placeholder="e.g. 0903 20 20 92"></div>
<div class="f"><label>Phone number shown on the site</label><input name="phone" value="<?= h(setting('phone')) ?>"></div></div>
<div class="f"><label>Address</label><input name="address" value="<?= h(setting('address')) ?>"></div>
<div class="g2"><div class="f"><label>Opening hours</label><input name="hours" value="<?= h(setting('hours')) ?>"></div>
<div class="f"><label>Email (optional)</label><input name="email" value="<?= h(setting('email')) ?>"></div></div>
<div class="g2"><div class="f"><label>Brand colour</label><select name="brand"><option value="green">Green & yellow</option><option value="blue" <?= setting('brand') === 'blue' ? 'selected' : '' ?>>Blue & yellow</option></select></div>
<div class="f"><label>Notice bar at the top of the market (optional)</label><input name="notice" value="<?= h(setting('notice')) ?>" placeholder="e.g. Free delivery in Addis Ababa this week"></div></div>
<button class="btn g">Save settings</button></form>
<?php break;

case 'me': ?>
<h1>My login</h1>
<div class="card"><p>Signed in as <b><?= h($me['username']) ?></b>.</p>
<form method="post"><?= csrf_field() ?><input type="hidden" name="do" value="password">
<div class="f"><label>Current password</label><input type="password" name="current" required autocomplete="current-password"></div>
<div class="g2"><div class="f"><label>New password (at least 10 characters)</label><input type="password" name="password" minlength="10" required autocomplete="new-password"></div>
<div class="f"><label>New password again</label><input type="password" name="password2" minlength="10" required autocomplete="new-password"></div></div>
<button class="btn g">Change password</button></form></div>
<?php break;

default: echo '<p>Page not found.</p>';
endswitch ?>
</main></body></html>
