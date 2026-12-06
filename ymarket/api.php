<?php
/* Bazargebeya public API: catalogue, signed-in buyer, and saving quote requests (split per seller). */
define('YM', 1);
require __DIR__ . '/lib.php';
header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
function has_acct(): bool { return !empty($_COOKIE['bzacct']) || !empty($_SERVER['HTTP_X_BZ_SESSION']); }
function buyer_out(array $b): array { return ['name' => $b['name'], 'phone' => $b['phone'], 'email' => $b['email'], 'city' => $b['city'], 'address' => $b['address'], 'business' => $b['business']]; }
function out($d, int $code = 200): void { http_response_code($code); echo json_encode($d, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES); exit; }

try {
  seed_products();
  $a = $_GET['a'] ?? '';

  if ($a === 'catalog') {
    header('Cache-Control: no-cache');
    $s = [];
    foreach (array_keys(YM_DEFAULTS) as $k) $s[$k] = setting($k);
    $sellers = [0 => seller_info(null)];
    foreach (all("SELECT * FROM accounts WHERE role='seller' AND status='approved'") as $acc) $sellers[(int)$acc['id']] = seller_info($acc);
    $rows = all("SELECT * FROM products WHERE status='visible' ORDER BY featured DESC, sort, id DESC");
    $rows = array_values(array_filter($rows, fn($p) => $p['seller_id'] === null || isset($sellers[(int)$p['seller_id']])));
    out(['settings' => $s, 'products' => array_map(fn($p) => product_out($p, $sellers), $rows)]);
  }

  if ($a === 'me') {
    header('Cache-Control: no-store');
    if (!has_acct()) out(['buyer' => null, 'seller' => null]);
    $b = acct_me('buyer'); $sl = acct_me('seller');
    out(['buyer' => $b ? ['name' => $b['name'], 'phone' => $b['phone'], 'email' => $b['email'], 'city' => $b['city'], 'address' => $b['address'], 'business' => $b['business']] : null,
         'seller' => $sl ? ['name' => $sl['business'] ?: $sl['name'], 'status' => $sl['status']] : null]);
  }

  if ($a === 'quote' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $who = who_hash();
    $recent = (int)(one('SELECT COUNT(*) n FROM quotes WHERE who=? AND created>?', [$who, time() - 3600])['n'] ?? 0);
    if ($recent >= 20) out(['error' => 'Too many requests, please try again later.'], 429);
    $d = json_decode((string)file_get_contents('php://input'), true);
    if (!is_array($d)) out(['error' => 'Bad request'], 400);
    $str = fn($k, $n = 300) => mb_substr(trim((string)($d[$k] ?? '')), 0, $n);
    $groups = [];
    foreach (array_slice((array)($d['items'] ?? []), 0, 50) as $it) {
      $p = one("SELECT id, name, price, seller_id FROM products WHERE id=? AND status='visible'", [(int)($it['id'] ?? 0)]);
      if (!$p) continue;
      $sid = $p['seller_id'] === null ? 0 : (int)$p['seller_id'];
      $groups[$sid][] = ['id' => (int)$p['id'], 'name' => $p['name'], 'qty' => max(1, min(100000, (int)($it['qty'] ?? 1))), 'price' => $p['price'] === null ? null : (int)$p['price']];
    }
    if (!$groups || $str('name') === '' || !phone_norm($str('phone'))) out(['error' => 'Missing details'], 400);
    $buyer = has_acct() ? acct_me('buyer') : null;
    $lat = is_numeric($d['lat'] ?? null) ? (float)$d['lat'] : null; $lng = is_numeric($d['lng'] ?? null) ? (float)$d['lng'] : null;
    $grp = bin2hex(random_bytes(6)); $ids = [];
    foreach ($groups as $sid => $items) {
      q('INSERT INTO quotes (created, name, company, phone, email, location, city, country, lat, lng, deliver_to, payment, notes, items, who, seller_id, buyer_id, grp) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)', [
        time(), $str('name', 120), $str('company', 120), $str('phone', 30), $str('email', 120), $str('location', 160), $str('city', 80), $str('country', 60),
        $lat, $lng, $str('deliver_to', 300), $str('payment', 40), $str('notes', 1000), json_encode($items, JSON_UNESCAPED_UNICODE), $who,
        $sid ?: null, $buyer ? (int)$buyer['id'] : null, $grp]);
      $ids[] = (int)db()->lastInsertId();
    }
    out(['ok' => true, 'ids' => $ids, 'account' => (bool)$buyer]);
  }

  /* ---- buyer sign-in for the Android app (JSON; session id returned for the X-BZ-Session header) ---- */
  if (in_array($a, ['login', 'register', 'logout', 'profile'], true)) {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') out(['error' => 'POST only'], 405);
    header('Cache-Control: no-store');
    $d = json_decode((string)file_get_contents('php://input'), true);
    if (!is_array($d)) out(['error' => 'Bad request'], 400);
    $str = fn($k, $n = 200) => mb_substr(trim((string)($d[$k] ?? '')), 0, $n);
    acct_session();
    if ($a === 'login') {
      [$acc, $err] = acct_login_ok('buyer', $str('phone', 30), (string)($d['password'] ?? ''));
      if (!$acc) out(['error' => $err], 401);
      if ($acc['status'] === 'suspended') { unset($_SESSION['acct_buyer']); out(['error' => 'This account is suspended.'], 403); }
      out(['ok' => true, 'sid' => session_id(), 'buyer' => buyer_out($acc)]);
    }
    if ($a === 'register') {
      $who = 'reg|' . who_hash();
      if ((int)(one('SELECT COUNT(*) n FROM login_fail WHERE who=? AND at>?', [$who, time() - 3600])['n'] ?? 0) >= 5) out(['error' => 'Too many new accounts from this connection. Try again later.'], 429);
      $ph = phone_norm($str('phone', 30)); $pw = (string)($d['password'] ?? ''); $name = $str('name', 80);
      if (mb_strlen($name) < 2) out(['error' => 'Please enter your name.'], 400);
      if (!$ph) out(['error' => 'Enter a valid Ethiopian phone number, e.g. 0911 234 567.'], 400);
      if (strlen($pw) < 8) out(['error' => 'Password: at least 8 characters.'], 400);
      if (one('SELECT id FROM accounts WHERE role=? AND phone=?', ['buyer', $ph])) out(['error' => 'An account with this phone number already exists. Please sign in.'], 409);
      q('INSERT INTO accounts (role, phone, pass, name, email, city, address, business, status, created) VALUES (?,?,?,?,?,?,?,?,?,?)', [
        'buyer', $ph, password_hash($pw, PASSWORD_DEFAULT), $name, $str('email', 120), $str('city', 60), $str('address', 200), $str('business', 120), 'active', time()]);
      q('INSERT INTO login_fail (who, at) VALUES (?,?)', [$who, time()]);
      $id = (int)db()->lastInsertId();
      session_regenerate_id(true); $_SESSION['acct_buyer'] = $id;
      out(['ok' => true, 'sid' => session_id(), 'buyer' => buyer_out(one('SELECT * FROM accounts WHERE id=?', [$id]))]);
    }
    $me = acct_me('buyer');
    if ($a === 'logout') { unset($_SESSION['acct_buyer']); out(['ok' => true]); }
    if (!$me) out(['error' => 'Please sign in again.'], 401);
    q('UPDATE accounts SET name=?, email=?, city=?, address=?, business=? WHERE id=?', [$str('name', 80) ?: $me['name'], $str('email', 120), $str('city', 60), $str('address', 200), $str('business', 120), $me['id']]);
    out(['ok' => true, 'buyer' => buyer_out(one('SELECT * FROM accounts WHERE id=?', [$me['id']]))]);
  }

  if ($a === 'myquotes') {
    header('Cache-Control: no-store');
    $me = has_acct() ? acct_me('buyer') : null;
    if (!$me) out(['error' => 'Please sign in again.'], 401);
    $rows = all('SELECT * FROM quotes WHERE buyer_id=? ORDER BY id DESC LIMIT 200', [$me['id']]);
    $sel = [];
    $res = [];
    foreach ($rows as $r) {
      $sid = (int)($r['seller_id'] ?? 0);
      if (!isset($sel[$sid])) { $acc = $sid ? one('SELECT * FROM accounts WHERE id=?', [$sid]) : null; $sel[$sid] = seller_info($acc ?: null); }
      $res[] = ['id' => (int)$r['id'], 'created' => (int)$r['created'], 'items' => json_decode($r['items'], true) ?: [], 'seller' => $sel[$sid],
        'replied' => $r['replied'] ? (int)$r['replied'] : null, 'reply' => $r['replied'] ? (string)$r['reply'] : '', 'reply_total' => $r['reply_total'] === null ? null : (int)$r['reply_total']];
    }
    out(['buyer' => buyer_out($me), 'quotes' => $res]);
  }

  out(['error' => 'Unknown request'], 400);
} catch (Throwable $e) {
  error_log('ym api: ' . $e->getMessage());
  out(['error' => 'Server error'], 500);
}
