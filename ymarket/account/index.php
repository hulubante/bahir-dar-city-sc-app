<?php
/* Bazargebeya — buyer account: register, sign in, saved details, quote request history with seller replies */
define('YM', 1);
require dirname(__DIR__) . '/lib.php';
acct_session();
$me = acct_me('buyer');
$p = $_GET['p'] ?? ($me ? 'requests' : 'login');
$ret = (string)($_GET['ret'] ?? $_POST['ret'] ?? '');
$ret = preg_match('~^/[A-Za-z0-9/_?=&.#-]*$~', $ret) && !str_starts_with($ret, '//') ? $ret : '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  if (!csrf_ok()) go_to('?p=' . urlencode($p), 'The form expired. Please try again.', 'err');
  $do = $_POST['do'] ?? '';

  if ($do === 'register') {
    $ph = phone_norm((string)($_POST['phone'] ?? ''));
    $pw = (string)($_POST['password'] ?? '');
    $name = trim((string)($_POST['name'] ?? ''));
    $_SESSION['form'] = array_intersect_key($_POST, array_flip(['name', 'phone', 'email', 'city', 'address', 'business']));
    $back = '?p=register' . ($ret ? '&ret=' . urlencode($ret) : '');
    if (mb_strlen($name) < 2) go_to($back, 'Please enter your name.', 'err');
    if (!$ph) go_to($back, 'Enter a valid Ethiopian phone number, e.g. 0911 234 567.', 'err');
    if (strlen($pw) < 8 || $pw !== ($_POST['password2'] ?? '')) go_to($back, 'Password: at least 8 characters, and both entries must match.', 'err');
    if (one('SELECT id FROM accounts WHERE role=? AND phone=?', ['buyer', $ph])) go_to('?p=login' . ($ret ? '&ret=' . urlencode($ret) : ''), 'An account with this phone number already exists. Please sign in.', 'err');
    q('INSERT INTO accounts (role, phone, pass, name, email, city, address, business, status, created) VALUES (?,?,?,?,?,?,?,?,?,?)', [
      'buyer', $ph, password_hash($pw, PASSWORD_DEFAULT), mb_substr($name, 0, 80), mb_substr(trim((string)($_POST['email'] ?? '')), 0, 120),
      mb_substr(trim((string)($_POST['city'] ?? '')), 0, 60), mb_substr(trim((string)($_POST['address'] ?? '')), 0, 200), mb_substr(trim((string)($_POST['business'] ?? '')), 0, 120), 'active', time()]);
    $id = (int)db()->lastInsertId();
    unset($_SESSION['form']);
    session_regenerate_id(true); $_SESSION['acct_buyer'] = $id;
    go_to($ret ?: '?p=requests', 'Welcome! Your account is ready.');
  }

  if ($do === 'login') {
    [$a, $err] = acct_login_ok('buyer', (string)($_POST['phone'] ?? ''), (string)($_POST['password'] ?? ''));
    if (!$a) go_to('?p=login' . ($ret ? '&ret=' . urlencode($ret) : ''), $err, 'err');
    go_to($ret ?: '?p=requests');
  }

  if (!$me) go_to('?p=login');
  if ($do === 'logout') { unset($_SESSION['acct_buyer']); go_to('/', ''); }

  if ($do === 'profile') {
    q('UPDATE accounts SET name=?, email=?, city=?, address=?, business=? WHERE id=?', [
      mb_substr(trim((string)($_POST['name'] ?? '')), 0, 80) ?: $me['name'], mb_substr(trim((string)($_POST['email'] ?? '')), 0, 120),
      mb_substr(trim((string)($_POST['city'] ?? '')), 0, 60), mb_substr(trim((string)($_POST['address'] ?? '')), 0, 200), mb_substr(trim((string)($_POST['business'] ?? '')), 0, 120), $me['id']]);
    go_to('?p=profile', 'Saved. These details fill in your next quote request.');
  }

  if ($do === 'password') {
    if (!password_verify((string)($_POST['current'] ?? ''), $me['pass'])) go_to('?p=profile', 'Your current password is not correct.', 'err');
    $pw = (string)($_POST['password'] ?? '');
    if (strlen($pw) < 8 || $pw !== ($_POST['password2'] ?? '')) go_to('?p=profile', 'New password: at least 8 characters, both entries must match.', 'err');
    q('UPDATE accounts SET pass=? WHERE id=?', [password_hash($pw, PASSWORD_DEFAULT), $me['id']]);
    session_regenerate_id(true);
    go_to('?p=profile', 'Password changed.');
  }
  go_to('?p=requests');
}

if (!$me && !in_array($p, ['login', 'register'], true)) $p = 'login';
$money = fn($n) => 'ETB ' . number_format((int)$n);
page_head('My account');
$links = $me ? ['requests' => ['My quote requests', '?p=requests'], 'profile' => ['My details', '?p=profile'], 'market' => ['Back to the market', '/']]
             : ['login' => ['Sign in', '?p=login'], 'register' => ['Create account', '?p=register'], 'market' => ['Back to the market', '/']];
page_top($links, $p);
$form = $_SESSION['form'] ?? []; $fv = fn($k) => h($form[$k] ?? '');
$retIn = $ret ? '<input type="hidden" name="ret" value="' . h($ret) . '">' : '';

switch ($p):
case 'login': ?>
<div class="card narrow"><h1>Sign in</h1>
<form method="post"><?= csrf_in() ?><?= $retIn ?><input type="hidden" name="do" value="login">
<div class="f"><label>Phone number</label><input name="phone" inputmode="tel" autocomplete="tel" placeholder="09xx xxx xxx" required></div>
<div class="f"><label>Password</label><input type="password" name="password" autocomplete="current-password" required></div>
<button class="btn g">Sign in</button></form>
<p class="small muted">No account yet? <a href="?p=register<?= $ret ? '&ret=' . urlencode($ret) : '' ?>">Create one</a>. You can also request quotes without an account. Forgot your password? Contact us on <a href="https://wa.me/<?= h(wa_number(setting('whatsapp'))) ?>">WhatsApp</a>.</p>
<p class="small muted">Selling? <a href="/seller/">Seller sign-in is here</a>.</p></div>
<?php break;

case 'register': ?>
<div class="card narrow"><h1>Create your account</h1>
<p class="small muted">Save your details for faster quote requests and see sellers' replies in one place.</p>
<form method="post"><?= csrf_in() ?><?= $retIn ?><input type="hidden" name="do" value="register">
<div class="f"><label>Full name *</label><input name="name" value="<?= $fv('name') ?>" required maxlength="80" autocomplete="name"></div>
<div class="f"><label>Phone number * (you sign in with it)</label><input name="phone" value="<?= $fv('phone') ?>" inputmode="tel" required placeholder="09xx xxx xxx" autocomplete="tel"></div>
<div class="f"><label>Company / business (optional)</label><input name="business" value="<?= $fv('business') ?>" maxlength="120" autocomplete="organization"></div>
<div class="g2"><div class="f"><label>City / Town</label><input name="city" value="<?= $fv('city') ?>" maxlength="60"></div><div class="f"><label>Email (optional)</label><input name="email" type="email" value="<?= $fv('email') ?>" maxlength="120"></div></div>
<div class="f"><label>Delivery address / area</label><input name="address" value="<?= $fv('address') ?>" maxlength="200"></div>
<div class="g2"><div class="f"><label>Password * (8+ characters)</label><input type="password" name="password" minlength="8" required autocomplete="new-password"></div><div class="f"><label>Password again *</label><input type="password" name="password2" minlength="8" required autocomplete="new-password"></div></div>
<button class="btn g">Create account</button></form></div>
<?php break;

case 'requests':
  $rows = all('SELECT * FROM quotes WHERE buyer_id=? ORDER BY id DESC LIMIT 200', [$me['id']]);
  $sel = []; foreach (array_unique(array_filter(array_column($rows, 'seller_id'))) as $sid) { $a = one('SELECT * FROM accounts WHERE id=?', [$sid]); if ($a) $sel[$sid] = seller_info($a); } ?>
<h1>Hello, <?= h(explode(' ', $me['name'])[0]) ?></h1>
<?php if (!$rows): ?><div class="card"><p>You have not sent any quote requests yet.</p><a class="btn g" href="/">Browse the market</a></div><?php endif ?>
<?php foreach ($rows as $r): $it = json_decode($r['items'], true) ?: []; $s = $r['seller_id'] ? ($sel[$r['seller_id']] ?? seller_info(null)) : seller_info(null); ?>
<div class="card"><div style="display:flex;justify-content:space-between;gap:10px;flex-wrap:wrap"><b>Request #<?= $r['id'] ?> to <?= h($s['name']) ?></b><span class="muted small"><?= date('j M Y, H:i', $r['created']) ?> · <span class="pill <?= $r['replied'] ? 'replied' : 'new' ?>"><?= $r['replied'] ? 'Seller replied' : 'Waiting for reply' ?></span></span></div>
<ul style="margin:8px 0"><?php foreach ($it as $x): ?><li><?= h($x['name']) ?> × <?= (int)$x['qty'] ?><?= $x['price'] !== null ? ' <span class="muted small">(listed ' . $money($x['price']) . ' each)</span>' : '' ?></li><?php endforeach ?></ul>
<?php if ($r['replied']): ?><div class="reply"><b>Reply from <?= h($s['name']) ?></b><?= $r['reply_total'] !== null ? ' · Total offered: <b>' . $money($r['reply_total']) . '</b>' : '' ?><div><?= nl2br(h($r['reply'])) ?></div><div class="small muted"><?= date('j M Y, H:i', $r['replied']) ?></div></div><?php endif ?>
<p class="small" style="margin:8px 0 0"><a href="https://wa.me/<?= h($s['whatsapp']) ?>" target="_blank" rel="noopener">WhatsApp <?= h($s['name']) ?></a> · <a href="tel:<?= h($s['phone']) ?>">Call</a></p></div>
<?php endforeach ?>
<form method="post"><?= csrf_in() ?><input type="hidden" name="do" value="logout"><button class="btn s">Sign out</button></form>
<?php break;

case 'profile': ?>
<h1>My details</h1>
<form method="post" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="profile">
<p class="small muted">Sign-in phone: <b><?= h($me['phone']) ?></b>. These details fill in your quote requests automatically.</p>
<div class="g2"><div class="f"><label>Full name</label><input name="name" value="<?= h($me['name']) ?>"></div><div class="f"><label>Company / business</label><input name="business" value="<?= h($me['business']) ?>"></div></div>
<div class="g2"><div class="f"><label>City / Town</label><input name="city" value="<?= h($me['city']) ?>"></div><div class="f"><label>Email</label><input name="email" type="email" value="<?= h($me['email']) ?>"></div></div>
<div class="f"><label>Delivery address / area</label><input name="address" value="<?= h($me['address']) ?>"></div>
<button class="btn g">Save</button></form>
<form method="post" class="card"><?= csrf_in() ?><input type="hidden" name="do" value="password"><h2>Change password</h2>
<div class="f"><label>Current password</label><input type="password" name="current" required autocomplete="current-password"></div>
<div class="g2"><div class="f"><label>New password</label><input type="password" name="password" minlength="8" required autocomplete="new-password"></div><div class="f"><label>New password again</label><input type="password" name="password2" minlength="8" required autocomplete="new-password"></div></div>
<button class="btn g">Change password</button></form>
<?php break;
default: echo '<p>Page not found.</p>';
endswitch;
page_end();
