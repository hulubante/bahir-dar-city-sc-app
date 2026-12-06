<?php
/* Bazargebeya public API: catalogue, signed-in buyer, and saving quote requests (split per seller). */
define('YM', 1);
require __DIR__ . '/lib.php';
header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');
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
    if (empty($_COOKIE['bzacct'])) out(['buyer' => null, 'seller' => null]);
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
    $buyer = !empty($_COOKIE['bzacct']) ? acct_me('buyer') : null;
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

  out(['error' => 'Unknown request'], 400);
} catch (Throwable $e) {
  error_log('ym api: ' . $e->getMessage());
  out(['error' => 'Server error'], 500);
}
