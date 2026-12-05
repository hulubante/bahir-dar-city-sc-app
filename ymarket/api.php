<?php
/* Youtopia Market public API: the product catalogue, and saving quote requests. */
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
    $rows = all("SELECT * FROM products WHERE status='visible' ORDER BY featured DESC, sort, id");
    out(['settings' => $s, 'products' => array_map('product_out', $rows)]);
  }

  if ($a === 'quote' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $who = who_hash();
    $recent = (int)(one('SELECT COUNT(*) n FROM quotes WHERE who=? AND created>?', [$who, time() - 3600])['n'] ?? 0);
    if ($recent >= 10) out(['error' => 'Too many requests, please try again later.'], 429);
    $d = json_decode((string)file_get_contents('php://input'), true);
    if (!is_array($d)) out(['error' => 'Bad request'], 400);
    $str = fn($k, $n = 300) => mb_substr(trim((string)($d[$k] ?? '')), 0, $n);
    $items = [];
    foreach (array_slice((array)($d['items'] ?? []), 0, 50) as $it) {
      $p = one('SELECT id, name, price FROM products WHERE id=?', [(int)($it['id'] ?? 0)]);
      if ($p) $items[] = ['id' => (int)$p['id'], 'name' => $p['name'], 'qty' => max(1, min(100000, (int)($it['qty'] ?? 1))), 'price' => $p['price'] === null ? null : (int)$p['price']];
    }
    if (!$items || $str('name') === '' || !preg_match('/^(?:\+?251|0)?[79]\d{8}$/', preg_replace('/[\s-]/', '', $str('phone')))) out(['error' => 'Missing details'], 400);
    $lat = is_numeric($d['lat'] ?? null) ? (float)$d['lat'] : null; $lng = is_numeric($d['lng'] ?? null) ? (float)$d['lng'] : null;
    q('INSERT INTO quotes (created, name, company, phone, email, location, city, country, lat, lng, deliver_to, payment, notes, items, who) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)', [
      time(), $str('name', 120), $str('company', 120), $str('phone', 30), $str('email', 120), $str('location', 160), $str('city', 80), $str('country', 60),
      $lat, $lng, $str('deliver_to', 300), $str('payment', 40), $str('notes', 1000), json_encode($items, JSON_UNESCAPED_UNICODE), $who]);
    out(['ok' => true, 'id' => (int)db()->lastInsertId()]);
  }

  out(['error' => 'Unknown request'], 400);
} catch (Throwable $e) {
  error_log('ym api: ' . $e->getMessage());
  out(['error' => 'Server error'], 500);
}
