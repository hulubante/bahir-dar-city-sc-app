<?php
/* Bazargebeya — seller area: register, sign in, profile, own products, incoming quote requests */
define('YM', 1);
require dirname(__DIR__) . '/lib.php';
acct_session();
$me = acct_me('seller');
$p = $_GET['p'] ?? ($me ? 'home' : 'login');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  if (!csrf_ok()) go_to('?p=' . urlencode($p), 'The form expired. Please try again.', 'err');
  $do = $_POST['do'] ?? '';

  if ($do === 'register') {
    $ph = phone_norm((string)($_POST['phone'] ?? ''));
    $pw = (string)($_POST['password'] ?? '');
    $biz = trim((string)($_POST['business'] ?? '')); $name = trim((string)($_POST['name'] ?? ''));
    $keep = array_intersect_key($_POST, array_flip(['business', 'name', 'phone', 'whatsapp', 'email', 'city', 'address', 'about']));
    $_SESSION['form'] = $keep;
    if (mb_strlen($biz) < 2 || mb_strlen($name) < 2) go_to('?p=register', 'Please enter your business name and your name.', 'err');
    if (!$ph) go_to('?p=register', 'Enter a valid Ethiopian phone number, e.g. 0911 234 567.', 'err');
    if (strlen($pw) < 8 || $pw !== ($_POST['password2'] ?? '')) go_to('?p=register', 'Password: at least 8 characters, and both entries must match.', 'err');
    if (one('SELECT id FROM accounts WHERE role=? AND phone=?', ['seller', $ph])) go_to('?p=login', 'A seller account with this phone number already exists. Please sign in.', 'err');
    if (empty($_POST['agree'])) go_to('?p=register', 'Please confirm that you will only list real products you can supply.', 'err');
    $wa = (string)($_POST['whatsapp'] ?? '') !== '' ? phone_norm((string)$_POST['whatsapp']) : $ph;
    q('INSERT INTO accounts (role, phone, pass, name, email, city, address, business, whatsapp, about, status, created) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)', [
      'seller', $ph, password_hash($pw, PASSWORD_DEFAULT), mb_substr($name, 0, 80), mb_substr(trim((string)($_POST['email'] ?? '')), 0, 120),
      mb_substr(trim((string)($_POST['city'] ?? '')), 0, 60), mb_substr(trim((string)($_POST['address'] ?? '')), 0, 200), mb_substr($biz, 0, 120),
      $wa ?: $ph, mb_substr(trim((string)($_POST['about'] ?? '')), 0, 1000), 'pending', time()]);
    unset($_SESSION['form']);
    session_regenerate_id(true); $_SESSION['acct_seller'] = (int)db()->lastInsertId();
    go_to('?p=home', 'Welcome! Your seller account is created and waiting for approval. You can already add your products; they appear on the market once you are approved.');
  }

  if ($do === 'login') {
    [$a, $err] = acct_login_ok('seller', (string)($_POST['phone'] ?? ''), (string)($_POST['password'] ?? ''));
    if (!$a) go_to('?p=login', $err, 'err');
    go_to('?p=home');
  }

  if (!$me) go_to('?p=login');

  if ($do === 'logout') { unset($_SESSION['acct_seller']); go_to('?p=login', 'You are signed out.'); }

  if ($do === 'product_save') {
    $id = (int)($_POST['id'] ?? 0);
    $old = $id ? one('SELECT * FROM products WHERE id=? AND seller_id=?', [$id, $me['id']]) : null;
    if ($id && !$old) go_to('?p=products', 'That product was not found.', 'err');
    if (!$old && (int)one('SELECT COUNT(*) n FROM products WHERE seller_id=?', [$me['id']])['n'] >= 300) go_to('?p=products', 'You have reached the limit of 300 products.', 'err');
    [$nid, $bad, $err] = product_from_post($old, (int)$me['id']);
    if ($err) go_to('?p=product' . ($id ? "&id=$id" : ''), $err, 'err');
    go_to("?p=product&id=$nid", 'Product saved.' . ($bad ? " $bad photo(s) could not be read and were skipped." : '') . ($me['status'] !== 'approved' ? ' It will appear on the market once your account is approved.' : ''), $bad ? 'err' : 'ok');
  }

  if ($do === 'product_delete') {
    $old = one('SELECT * FROM products WHERE id=? AND seller_id=?', [(int)($_POST['id'] ?? 0), $me['id']]);
    if ($old) {
      foreach ((json_decode($old['images'], true) ?: []) as $u) if (str_starts_with($u, '/uploads/') && !str_contains($u, '..')) @unlink(YM_ROOT . $u);
      q('DELETE FROM products WHERE id=?', [$old['id']]);
    }
    go_to('?p=products', 'Product deleted.');
  }

  if ($do === 'reply') {
    $r = one('SELECT * FROM quotes WHERE id=? AND seller_id=?', [(int)($_POST['id'] ?? 0), $me['id']]);
    if (!$r) go_to('?p=requests', 'Request not found.', 'err');
    $tot = preg_replace('/\D/', '', (string)($_POST['reply_total'] ?? ''));
    $st = in_array($_POST['status'] ?? '', ['new', 'contacted', 'won', 'lost'], true) ? $_POST['status'] : 'contacted';
    $reply = mb_substr(trim((string)($_POST['reply'] ?? '')), 0, 2000);
    q('UPDATE quotes SET reply=?, reply_total=?, replied=?, status=? WHERE id=?', [$reply, $tot === '' ? null : (int)$tot, $reply !== '' ? time() : $r['replied'], $st, $r['id']]);
    go_to('?p=request&id=' . $r['id'], 'Saved.' . ($reply !== '' && $r['buyer_id'] ? ' The buyer can see your reply in their account.' : ''));
  }

  if ($do === 'profile') {
    $wa = phone_norm((string)($_POST['whatsapp'] ?? ''));
    q('UPDATE accounts SET business=?, name=?, email=?, city=?, address=?, whatsapp=?, about=? WHERE id=?', [
      mb_substr(trim((string)($_POST['business'] ?? '')), 0, 120) ?: $me['business'], mb_substr(trim((string)($_POST['name'] ?? '')), 0, 80) ?: $me['name'],
      mb_substr(trim((string)($_POST['email'] ?? '')), 0, 120), mb_substr(trim((string)($_POST['city'] ?? '')), 0, 60), mb_substr(trim((string)($_POST['address'] ?? '')), 0, 200),
      $wa ?: $me['phone'], mb_substr(trim((string)($_POST['about'] ?? '')), 0, 1000), $me['id']]);
    go_to('?p=profile', 'Profile saved.');
  }

  if ($do === 'password') {
    if (!password_verify((string)($_POST['current'] ?? ''), $me['pass'])) go_to('?p=profile', 'Your current password is not correct.', 'err');
    $pw = (string)($_POST['password'] ?? '');
    if (strlen($pw) < 8 || $pw !== ($_POST['password2'] ?? '')) go_to('?p=profile', 'New password: at least 8 characters, both entries must match.', 'err');
    q('UPDATE accounts SET pass=? WHERE id=?', [password_hash($pw, PASSWORD_DEFAULT), $me['id']]);
    session_regenerate_id(true);
    go_to('?p=profile', 'Password changed.');
  }
  go_to('?p=home');
}

if (!$me && !in_array($p, ['login', 'register'], true)) $p = 'login';
$money = fn($n) => 'ETB ' . number_format((int)$n);
$newQ = $me ? (int)one("SELECT COUNT(*) n FROM quotes WHERE seller_id=? AND status='new'", [$me['id']])['n'] : 0;
page_head('Seller');
$links = $me ? ['home' => ['Dashboard', '?p=home'], 'products' => ['My products', '?p=products'], 'requests' => ['Quote requests' . ($newQ ? '<span class="badge">' . $newQ . '</span>' : ''), '?p=requests'], 'profile' => ['My business', '?p=profile'], 'market' => ['View market ↗', '/']]
             : ['login' => ['Sign in', '?p=login'], 'register' => ['Register as a seller', '?p=register'], 'market' => ['Back to the market', '/']];
page_top($links, $p === 'product' ? 'products' : ($p === 'request' ? 'requests' : $p));
$form = $_SESSION['form'] ?? []; $fv = fn($k) => h($form[$k] ?? '');

switch ($p):
case 'login': ?>
<div class="card narrow"><h1>Seller sign in</h1>
<form method="post"><?= csrf_in() ?><input type="hidden" name="do" value="login">
<div class="f"><label>Phone number</label><input name="phone" inputmode="tel" autocomplete="tel" placeholder="09xx xxx xxx" required></div>
<div class="f"><label>Password</label><input type="password" name="password" autocomplete="current-password" required></div>
<button class="btn g">Sign in</button></form>
<p class="small muted">New here? <a href="?p=register">Register your business</a>. Forgot your password? Contact <?= h(setting('market_name')) ?> on <a href="https://wa.me/<?= h(wa_number(setting('whatsapp'))) ?>">WhatsApp</a> to reset it.</p></div>
<?php break;

case 'register': ?>
<div class="card" style="max-width:720px;margin:0 auto"><h1>Sell on <?= h(setting('market_name')) ?></h1>
<p class="muted">Register your business, add your products, and receive quote requests from buyers in your dashboard and on WhatsApp. New sellers are checked before their products appear on the market.</p>
<form method="post"><?= csrf_in() ?><input type="hidden" name="do" value="register">
<div class="g2"><div class="f"><label>Business name *</label><input name="business" value="<?= $fv('business') ?>" required maxlength="120"></div>
<div class="f"><label>Your full name *</label><input name="name" value="<?= $fv('name') ?>" required maxlength="80" autocomplete="name"></div></div>
<div class="g2"><div class="f"><label>Phone number * (you sign in with it)</label><input name="phone" value="<?= $fv('phone') ?>" inputmode="tel" required placeholder="09xx xxx xxx" autocomplete="tel"></div>
<div class="f"><label>WhatsApp number for requests (if different)</label><input name="whatsapp" value="<?= $fv('whatsapp') ?>" inputmode="tel" placeholder="09xx xxx xxx"></div></div>
<div class="g2"><div class="f"><label>City / Town</label><input name="city" value="<?= $fv('city') ?>" maxlength="60"></div>
<div class="f"><label>Email (optional)</label><input name="email" type="email" value="<?= $fv('email') ?>" maxlength="120"></div></div>
<div class="f"><label>Business address</label><input name="address" value="<?= $fv('address') ?>" maxlength="200" placeholder="Building, area, city"></div>
<div class="f"><label>About your business (what you sell)</label><textarea name="about" rows="3" maxlength="1000"><?= $fv('about') ?></textarea></div>
<div class="g2"><div class="f"><label>Password * (at least 8 characters)</label><input type="password" name="password" minlength="8" required autocomplete="new-password"></div>
<div class="f"><label>Password again *</label><input type="password" name="password2" minlength="8" required autocomplete="new-password"></div></div>
<div class="f"><label style="font-weight:600"><input type="checkbox" name="agree" value="1" required> I will only list real products that my business can supply, with my own photos and honest prices.</label></div>
<button class="btn g">Create seller account</button> <a class="btn s" href="?p=login">I already have an account</a></form></div>
<?php break;

case 'home':
  $np = (int)one('SELECT COUNT(*) n FROM products WHERE seller_id=?', [$me['id']])['n'];
  $nq = (int)one('SELECT COUNT(*) n FROM quotes WHERE seller_id=?', [$me['id']])['n']; ?>
<h1><?= h($me['business'] ?: $me['name']) ?></h1>
<?php if ($me['status'] === 'pending'): ?><div class="flash info">Your account is waiting for approval by <?= h(setting('market_name')) ?>. You can add products now; they will appear on the market once you are approved.</div>
<?php elseif ($me['status'] === 'suspended'): ?><div class="flash err">Your seller account is suspended, so your products are not shown on the market. Please contact <?= h(setting('market_name')) ?>.</div>
<?php else: ?><div class="flash ok">Your account is approved. Your visible products are on the market.</div><?php endif ?>
<div class="card"><p><b><?= $np ?></b> product<?= $np === 1 ? '' : 's' ?> · <b><?= $newQ ?></b> new request<?= $newQ === 1 ? '' : 's' ?> · <b><?= $nq ?></b> request<?= $nq === 1 ? '' : 's' ?> in total</p>
<a class="btn g" href="?p=product">+ Add a product</a> <a class="btn s" href="?p=requests">See quote requests</a></div>
<form method="post"><?= csrf_in() ?><input type="hidden" name="do" value="logout"><button class="btn s">Sign out</button></form>
<?php break;

case 'products':
  $rows = all('SELECT * FROM products WHERE seller_id=? ORDER BY id DESC', [$me['id']]); ?>
<h1>My products</h1><p><a class="btn g" href="?p=product">+ Add a product</a></p>
<div class="card" style="padding:0 8px"><?php if (!$rows): ?><p class="muted" style="padding:10px">No products yet.</p><?php else: ?>
<table><tr><th></th><th>Product</th><th class="hide-m">Category</th><th>Price</th><th>Status</th></tr>
<?php foreach ($rows as $r): $im = json_decode($r['images'], true) ?: []; ?><tr><td><?php if ($im): ?><img src="<?= h($im[0]) ?>" alt="" loading="lazy"><?php endif ?></td>
<td><a href="?p=product&id=<?= $r['id'] ?>"><b><?= h($r['name']) ?></b></a></td><td class="hide-m small"><?= h(YM_CATS[$r['cat']][0] ?? '') ?><div class="muted"><?= h($r['sub']) ?></div></td>
<td><?= $r['price'] === null ? '<span class="muted small">On request</span>' : $money($r['price']) ?></td><td><span class="pill <?= h($r['status']) ?>"><?= $r['status'] === 'hidden' ? 'Hidden' : 'Visible' ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<?php break;

case 'product':
  $id = (int)($_GET['id'] ?? 0); $r = $id ? one('SELECT * FROM products WHERE id=? AND seller_id=?', [$id, $me['id']]) : null;
  if ($id && !$r) { echo '<p>Product not found.</p>'; break; }
  $r = $r ?: ['id' => 0, 'name' => '', 'cat' => 'equip', 'sub' => '', 'description' => '', 'specs' => '{}', 'images' => '[]', 'price' => null, 'unit' => '', 'status' => 'visible']; ?>
<h1><?= $r['id'] ? 'Edit product' : 'Add a product' ?></h1>
<form method="post" enctype="multipart/form-data" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="product_save"><input type="hidden" name="id" value="<?= (int)$r['id'] ?>">
<?php product_form($r) ?><button class="btn g">Save product</button> <a class="btn s" href="?p=products">Back</a></form>
<?php if ($r['id']): ?><form method="post" onsubmit="return confirm('Delete this product and its photos? This cannot be undone.')"><?= csrf_in() ?><input type="hidden" name="do" value="product_delete"><input type="hidden" name="id" value="<?= (int)$r['id'] ?>"><button class="btn d">Delete product</button></form><?php endif ?>
<?php break;

case 'requests':
  $rows = all('SELECT * FROM quotes WHERE seller_id=? ORDER BY id DESC LIMIT 300', [$me['id']]); ?>
<h1>Quote requests</h1>
<div class="card" style="padding:0 8px"><?php if (!$rows): ?><p class="muted" style="padding:10px">No requests yet. When a buyer sends a quote request for your products it appears here (and the buyer is sent to your WhatsApp).</p><?php else: ?>
<table><tr><th>#</th><th>When</th><th>Buyer</th><th class="hide-m">Items</th><th>Status</th></tr>
<?php foreach ($rows as $r): $it = json_decode($r['items'], true) ?: []; ?><tr><td><a href="?p=request&id=<?= $r['id'] ?>">#<?= $r['id'] ?></a></td><td class="small"><?= date('j M H:i', $r['created']) ?></td>
<td><?= h($r['name']) ?><div class="small muted"><?= h($r['phone']) ?> · <?= h($r['city']) ?></div></td><td class="hide-m small"><?= h(implode(', ', array_map(fn($x) => $x['name'] . ' × ' . $x['qty'], $it))) ?></td>
<td><span class="pill <?= h($r['status']) ?>"><?= h($r['status']) ?></span></td></tr><?php endforeach ?></table><?php endif ?></div>
<?php break;

case 'request':
  $r = one('SELECT * FROM quotes WHERE id=? AND seller_id=?', [(int)($_GET['id'] ?? 0), $me['id']]);
  if (!$r) { echo '<p>Request not found.</p>'; break; }
  $it = json_decode($r['items'], true) ?: []; $wa = wa_number($r['phone']); ?>
<h1>Request #<?= $r['id'] ?> <span class="pill <?= h($r['status']) ?>"><?= h($r['status']) ?></span></h1>
<div class="card"><table>
<tr><th>Received</th><td><?= date('l j F Y, H:i', $r['created']) ?></td></tr>
<tr><th>Buyer</th><td><b><?= h($r['name']) ?></b><?= $r['company'] ? ' · ' . h($r['company']) : '' ?><?= $r['buyer_id'] ? ' <span class="pill active">registered buyer</span>' : '' ?></td></tr>
<tr><th>Phone</th><td><?= h($r['phone']) ?> · <a href="tel:+<?= h($wa) ?>">Call</a> · <a href="https://wa.me/<?= h($wa) ?>" target="_blank" rel="noopener">WhatsApp</a></td></tr>
<tr><th>Location</th><td><?= h(trim($r['location'] . ', ' . $r['city'], ', ')) ?><?php if ($r['lat'] !== null): ?> · <a href="https://maps.google.com/?q=<?= (float)$r['lat'] ?>,<?= (float)$r['lng'] ?>" target="_blank" rel="noopener">Open map</a><?php endif ?></td></tr>
<tr><th>Payment</th><td><?= h($r['payment']) ?></td></tr><?php if ($r['notes']): ?><tr><th>Notes</th><td><?= nl2br(h($r['notes'])) ?></td></tr><?php endif ?></table></div>
<div class="card"><h2>Items</h2><table><tr><th>Product</th><th>Qty</th><th>Your listed price</th></tr>
<?php foreach ($it as $x): ?><tr><td><?= h($x['name']) ?></td><td><?= (int)$x['qty'] ?></td><td><?= $x['price'] === null ? '<span class="muted">On request</span>' : $money($x['price']) ?></td></tr><?php endforeach ?></table></div>
<form method="post" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="reply"><input type="hidden" name="id" value="<?= $r['id'] ?>">
<h2>Your quote / reply</h2><?php if (!$r['buyer_id']): ?><p class="small muted">This buyer has no account, so reply on WhatsApp or by phone. You can still keep your quote here for your records.</p><?php else: ?><p class="small muted">The buyer sees this reply in their account.</p><?php endif ?>
<div class="g2"><div class="f"><label>Total price offered (ETB)</label><input name="reply_total" inputmode="numeric" value="<?= $r['reply_total'] === null ? '' : (int)$r['reply_total'] ?>"></div>
<div class="f"><label>Status</label><select name="status"><?php foreach (['new' => 'New', 'contacted' => 'Contacted', 'won' => 'Won (sold)', 'lost' => 'Lost'] as $k => $l): ?><option value="<?= $k ?>" <?= $r['status'] === $k ? 'selected' : '' ?>><?= $l ?></option><?php endforeach ?></select></div></div>
<div class="f"><label>Message to the buyer (price details, delivery time, payment)</label><textarea name="reply" rows="4"><?= h($r['reply']) ?></textarea></div>
<button class="btn g">Save</button> <a class="btn s" href="?p=requests">Back</a></form>
<?php break;

case 'profile': ?>
<h1>My business</h1>
<form method="post" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="profile">
<p class="small muted">Status: <span class="pill <?= h($me['status']) ?>"><?= h($me['status']) ?></span> · Sign-in phone: <b><?= h($me['phone']) ?></b></p>
<div class="g2"><div class="f"><label>Business name</label><input name="business" value="<?= h($me['business']) ?>"></div><div class="f"><label>Your name</label><input name="name" value="<?= h($me['name']) ?>"></div></div>
<div class="g2"><div class="f"><label>WhatsApp for quote requests</label><input name="whatsapp" value="<?= h($me['whatsapp']) ?>" inputmode="tel"></div><div class="f"><label>Email</label><input name="email" type="email" value="<?= h($me['email']) ?>"></div></div>
<div class="g2"><div class="f"><label>City / Town</label><input name="city" value="<?= h($me['city']) ?>"></div><div class="f"><label>Address</label><input name="address" value="<?= h($me['address']) ?>"></div></div>
<div class="f"><label>About your business</label><textarea name="about" rows="3"><?= h($me['about']) ?></textarea></div>
<button class="btn g">Save</button></form>
<form method="post" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="password"><h2>Change password</h2>
<div class="f"><label>Current password</label><input type="password" name="current" required autocomplete="current-password"></div>
<div class="g2"><div class="f"><label>New password</label><input type="password" name="password" minlength="8" required autocomplete="new-password"></div><div class="f"><label>New password again</label><input type="password" name="password2" minlength="8" required autocomplete="new-password"></div></div>
<button class="btn g">Change password</button></form>
<form method="post"><?= csrf_in() ?><input type="hidden" name="do" value="logout"><button class="btn s">Sign out</button></form>
<?php break;
default: echo '<p>Page not found.</p>';
endswitch;
page_end();
