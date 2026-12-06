/* Bazargebeya — Android app (React Native / Expo).
   Reads the same catalogue as https://market.epowereth.com (managed in the admin panel)
   and sends quote requests to the admin panel + the seller's WhatsApp. */
import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ActivityIndicator, Alert, BackHandler, Dimensions, FlatList, Image, KeyboardAvoidingView, Linking, Platform,
  Pressable, RefreshControl, ScrollView, StatusBar, StyleSheet, Text, TextInput, View,
} from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Location from 'expo-location';

const SITE = 'https://market.epowereth.com';
const API = SITE + '/api.php';
const G = '#05572e', Y = '#ffc93c', INK = '#17171a', MUTE = '#62626a', LINE = '#e4e4e0', BG = '#f4f4f2', ERR = '#c4281f';

type Product = { id: number; name: string; cat: string; sub: string; description: string; specs: Record<string, string>; images: string[]; price: number | null; unit: string; featured: boolean };
type Settings = { market_name: string; seller_name: string; address: string; phone: string; whatsapp: string; hours: string; notice: string };
type Item = { id: number; q: number };
type Route = { name: 'home' } | { name: 'cat'; cat: string; sub?: string } | { name: 'product'; id: number } | { name: 'quote' } | { name: 'search'; q: string } | { name: 'sent'; url: string; first: string };

const CATS: [string, string, string][] = [
  ['veh', 'Vehicles', '🚗'], ['prop', 'Property', '🏠'], ['phone', 'Phones & Tablets', '📱'], ['elec', 'Electronics', '💻'],
  ['home', 'Home, Furniture & Appliances', '🛋️'], ['fashion', 'Fashion', '👗'], ['beauty', 'Beauty & Personal Care', '💄'],
  ['serv', 'Services', '🧰'], ['build', 'Repair & Construction', '👷'], ['equip', 'Commercial Equipment & Tools', '🛠️'],
  ['leis', 'Leisure & Activities', '🏋️'], ['kids', 'Babies & Kids', '🧸'], ['food', 'Food, Agriculture & Farming', '🌾'],
  ['pets', 'Animals & Pets', '🐾'], ['jobs', 'Jobs', '💼'], ['cv', 'Seeking Work - CVs', '📄'], ['biz', 'Business & Industry', '🏭'],
];
const SUBS: Record<string, string[]> = {
  veh: ['Cars', 'Motorcycles & Bajaj', 'Trucks & Heavy Vehicles', 'Vehicle Parts & Accessories'],
  prop: ['Houses & Apartments for Rent', 'Houses & Apartments for Sale', 'Land & Plots', 'Commercial Property'],
  phone: ['Mobile Phones', 'Tablets', 'Phone Accessories'],
  elec: ['Communication Systems', 'TV & Audio', 'Computers & Laptops', 'Solar & Power'],
  home: ['Furniture', 'Home Appliances', 'Kitchenware', 'Home Décor'],
  fashion: ['Clothing', 'Shoes', 'Bags', 'Watches & Jewellery', 'Traditional Wear'],
  beauty: ['Hair Care', 'Skin Care', 'Fragrances', 'Makeup'],
  serv: ['Cleaning', 'Repair Services', 'Events & Catering', 'Transport & Moving'],
  build: ['Building Materials', 'Electrical & Plumbing', 'Tools & Hardware'],
  equip: ['Bakery & Food Processing', 'Commercial Cooking & Snacks', 'Industrial Machinery'],
  leis: ['Sports & Fitness', 'Musical Instruments', 'Books & Games'],
  kids: ['Baby Care', 'Toys', "Kids' Clothing"],
  food: ['Agricultural Machinery', 'Food & Beverages', 'Coffee & Spices', 'Seeds & Farm Inputs'],
  pets: ['Livestock', 'Pets', 'Animal Feed'],
  jobs: ['Full-time', 'Part-time', 'Internships'],
  cv: ['Office & Admin', 'Technical & Engineering', 'Sales & Marketing'],
  biz: ['Business for Sale', 'Wholesale', 'Office Equipment'],
};
const catName = (k: string) => (CATS.find(c => c[0] === k) || ['', k])[1];
const money = (n: number) => 'ETB ' + Math.round(n).toLocaleString('en-US');
const priceTxt = (p: Product) => (p.price == null ? 'Price on request' : money(p.price) + (p.unit ? ' / ' + p.unit : ''));
const imgUrl = (u: string) => (u && u.startsWith('/') ? SITE + u : u);
const phoneOk = (v: string) => /^(?:\+?251|0)?[79]\d{8}$/.test(v.replace(/[\s-]/g, ''));
const W = Dimensions.get('window').width;

export default function App() {
  const [products, setProducts] = useState<Product[]>([]);
  const [settings, setSettings] = useState<Settings>({ market_name: 'Bazargebeya', seller_name: '', address: '', phone: '', whatsapp: '', hours: '', notice: '' });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [stack, setStack] = useState<Route[]>([{ name: 'home' }]);
  const [cart, setCart] = useState<Item[]>([]);
  const route = stack[stack.length - 1];
  const go = (r: Route) => setStack(s => [...s, r]);
  const back = () => setStack(s => (s.length > 1 ? s.slice(0, -1) : s));

  const load = useCallback(async () => {
    setError('');
    try {
      const r = await fetch(API + '?a=catalog', { headers: { 'Cache-Control': 'no-cache' } });
      const d = await r.json();
      setProducts(d.products || []);
      setSettings((s) => ({ ...s, ...(d.settings || {}) }));
    } catch (e) {
      setError('Could not load products. Check your internet connection and pull down to try again.');
    } finally { setLoading(false); }
  }, []);

  useEffect(() => { load(); AsyncStorage.getItem('bz_quote').then(v => { try { if (v) setCart(JSON.parse(v)); } catch {} }); }, [load]);
  useEffect(() => { AsyncStorage.setItem('bz_quote', JSON.stringify(cart)).catch(() => {}); }, [cart]);
  useEffect(() => {
    const h = BackHandler.addEventListener('hardwareBackPress', () => { if (stack.length > 1) { back(); return true; } return false; });
    return () => h.remove();
  }, [stack.length]);

  const byId = (id: number) => products.find(p => p.id === id);
  const addCart = (id: number, q: number) => setCart(c => { const x = c.find(i => i.id === id); return x ? c.map(i => (i.id === id ? { ...i, q: i.q + q } : i)) : [...c, { id, q }]; });
  const ctx = { products, settings, cart, setCart, addCart, byId, go, back, load, loading, error };

  let screen: React.ReactNode = null;
  if (route.name === 'home') screen = <Home ctx={ctx} />;
  else if (route.name === 'cat') screen = <CategoryScreen ctx={ctx} cat={route.cat} sub={route.sub} />;
  else if (route.name === 'search') screen = <SearchScreen ctx={ctx} q={route.q} />;
  else if (route.name === 'product') screen = <ProductScreen ctx={ctx} id={route.id} />;
  else if (route.name === 'quote') screen = <QuoteScreen ctx={ctx} />;
  else if (route.name === 'sent') screen = <SentScreen ctx={ctx} url={route.url} first={route.first} />;

  return (
    <View style={{ flex: 1, backgroundColor: BG }}>
      <StatusBar barStyle="light-content" backgroundColor={G} />
      <Header ctx={ctx} canBack={stack.length > 1} />
      {settings.notice ? <Text style={s.notice}>{settings.notice}</Text> : null}
      <View style={{ flex: 1 }}>{screen}</View>
    </View>
  );
}

/* ---------------- shared pieces ---------------- */
function Tibeb() {
  const n = Math.ceil(W / 14) + 1;
  return (
    <View style={s.tibeb}>
      {Array.from({ length: n }).map((_, i) => (
        <View key={i} style={[s.diamond, { backgroundColor: i % 2 ? Y : G }]} />
      ))}
    </View>
  );
}

function Header({ ctx, canBack }: any) {
  const [q, setQ] = useState('');
  return (
    <View style={{ backgroundColor: G, paddingTop: Platform.OS === 'android' ? (StatusBar.currentHeight || 24) + 6 : 44 }}>
      <View style={s.hrow}>
        {canBack ? <Pressable onPress={ctx.back} hitSlop={10} style={s.hbtn}><Text style={s.htxt}>‹</Text></Pressable> : null}
        <Image source={require('./assets/mark.png')} style={s.logo} />
        <Text style={s.brand} numberOfLines={1}>{ctx.settings.market_name || 'Bazargebeya'}</Text>
        <Pressable onPress={() => ctx.go({ name: 'quote' })} style={s.qbtn} accessibilityLabel="Quote list">
          <Text style={s.qtxt}>Quote list</Text><Text style={s.badge}>{ctx.cart.length}</Text>
        </Pressable>
      </View>
      <View style={s.search}>
        <TextInput value={q} onChangeText={setQ} placeholder="What are you looking for?" placeholderTextColor="#888" style={s.sinput}
          returnKeyType="search" onSubmitEditing={() => q.trim() && ctx.go({ name: 'search', q: q.trim() })} />
        <Pressable style={s.sbtn} onPress={() => q.trim() && ctx.go({ name: 'search', q: q.trim() })}><Text style={s.sbtxt}>Search</Text></Pressable>
      </View>
      <Tibeb />
    </View>
  );
}

function Card({ p, ctx }: { p: Product; ctx: any }) {
  return (
    <Pressable style={s.card} onPress={() => ctx.go({ name: 'product', id: p.id })}>
      <View style={s.cimgw}>
        {p.images[0] ? <Image source={{ uri: imgUrl(p.images[0]) }} style={s.cimg} resizeMode="contain" /> : null}
        {p.featured ? <Text style={s.tag}>Featured</Text> : null}
      </View>
      <View style={{ padding: 10 }}>
        <Text style={s.ctitle} numberOfLines={2}>{p.name}</Text>
        <Text style={s.csub} numberOfLines={1}>{p.sub || catName(p.cat)}</Text>
        <Text style={s.cprice}>{priceTxt(p)}</Text>
      </View>
    </Pressable>
  );
}

function Grid({ items, ctx, header, empty }: any) {
  return (
    <FlatList
      data={items}
      keyExtractor={(p: Product) => String(p.id)}
      numColumns={2}
      columnWrapperStyle={{ gap: 10, paddingHorizontal: 12 }}
      contentContainerStyle={{ gap: 10, paddingBottom: 30 }}
      renderItem={({ item }) => <View style={{ flex: 1 }}><Card p={item} ctx={ctx} /></View>}
      ListHeaderComponent={header}
      ListEmptyComponent={ctx.loading ? <ActivityIndicator color={G} style={{ marginTop: 40 }} /> : <Text style={s.empty}>{ctx.error || empty || 'No products here yet.'}</Text>}
      refreshControl={<RefreshControl refreshing={false} onRefresh={ctx.load} colors={[G]} />}
    />
  );
}

/* ---------------- screens ---------------- */
function Home({ ctx }: any) {
  const { products } = ctx;
  const sorted = useMemo(() => [...products].sort((a: Product, b: Product) => Number(b.featured) - Number(a.featured)), [products]);
  const popular = useMemo(() => {
    const m: Record<string, { cat: string; sub: string; items: Product[] }> = {};
    products.forEach((p: Product) => { if (!p.sub) return; const k = p.cat + '|' + p.sub; (m[k] = m[k] || { cat: p.cat, sub: p.sub, items: [] }).items.push(p); });
    return Object.values(m).sort((a, b) => b.items.length - a.items.length).slice(0, 4);
  }, [products]);
  const slides = useMemo(() => {
    const seen = new Set<string>(); const out: Product[] = [];
    [...products.filter((p: Product) => p.featured), ...products].forEach((p: Product) => { const k = p.sub || String(p.id); if (out.length < 5 && !seen.has(k) && p.images[0]) { seen.add(k); out.push(p); } });
    return out;
  }, [products]);
  const count = (k: string) => products.filter((p: Product) => p.cat === k).length;

  const header = (
    <View>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={s.trust}>
        {[['🤝', 'Real Ethiopian sellers'], ['💬', 'Quotes straight to WhatsApp'], ['🛠️', 'Installation & support']].map(([i, t]) => (
          <View key={t} style={s.tchip}><Text style={{ fontSize: 16 }}>{i}</Text><Text style={s.ttxt}>{t}</Text></View>
        ))}
      </ScrollView>
      {slides.length ? <Banner slides={slides} ctx={ctx} /> : null}
      <Text style={s.h2}>Categories</Text>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ paddingHorizontal: 12, gap: 10 }}>
        {CATS.map(([k, n, ic]) => (
          <Pressable key={k} style={s.ctile} onPress={() => ctx.go({ name: 'cat', cat: k })}>
            <Text style={{ fontSize: 26 }}>{ic}</Text><Text style={s.ctname} numberOfLines={2}>{n}</Text><Text style={s.ctcount}>{count(k)} listings</Text>
          </Pressable>
        ))}
      </ScrollView>
      {popular.length ? <Text style={s.h2}>Popular</Text> : null}
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ paddingHorizontal: 12, gap: 10 }}>
        {popular.map(g => { const p = g.items.find(x => x.featured) || g.items[0]; return (
          <Pressable key={g.cat + g.sub} style={s.pop} onPress={() => ctx.go({ name: 'cat', cat: g.cat, sub: g.sub })}>
            <Text style={s.popt}>{g.sub}</Text><Text style={s.ctcount}>{g.items.length} listings</Text>
            {p.images[0] ? <Image source={{ uri: imgUrl(p.images[0]) }} style={s.popimg} resizeMode="contain" /> : null}
          </Pressable>); })}
      </ScrollView>
      <Text style={s.h2}>Products for you</Text>
    </View>
  );
  return <Grid items={sorted} ctx={ctx} header={header} />;
}

function Banner({ slides, ctx }: { slides: Product[]; ctx: any }) {
  const ref = useRef<FlatList>(null);
  const [i, setI] = useState(0);
  const w = W - 24;
  useEffect(() => {
    const t = setInterval(() => { const n = (i + 1) % slides.length; ref.current?.scrollToOffset({ offset: n * w, animated: true }); setI(n); }, 5000);
    return () => clearInterval(t);
  }, [i, slides.length]);
  return (
    <View style={{ marginHorizontal: 12, marginTop: 12 }}>
      <FlatList ref={ref} data={slides} horizontal pagingEnabled showsHorizontalScrollIndicator={false} keyExtractor={p => String(p.id)}
        onMomentumScrollEnd={e => setI(Math.round(e.nativeEvent.contentOffset.x / w))}
        renderItem={({ item }) => (
          <Pressable style={[s.slide, { width: w }]} onPress={() => ctx.go({ name: 'product', id: item.id })}>
            <Text style={s.slsmall}>{item.featured ? 'Featured machine' : item.sub}</Text>
            <Text style={s.sltitle} numberOfLines={2}>{item.name}</Text>
            <Image source={{ uri: imgUrl(item.images[0]) }} style={{ flex: 1, marginVertical: 8 }} resizeMode="contain" />
            <Text style={s.slbtn}>View now</Text>
          </Pressable>
        )} />
      <View style={s.dots}>{slides.map((_, k) => <View key={k} style={[s.dot, k === i && s.doton]} />)}</View>
    </View>
  );
}

function CategoryScreen({ ctx, cat, sub }: any) {
  const [cur, setCur] = useState<string>(sub || '');
  const items = ctx.products.filter((p: Product) => p.cat === cat && (!cur || p.sub === cur));
  const header = (
    <View>
      <Text style={s.h1}>{cur || catName(cat)}</Text>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ paddingHorizontal: 12, gap: 8, paddingBottom: 12 }}>
        {['', ...(SUBS[cat] || [])].map(x => (
          <Pressable key={x || 'all'} onPress={() => setCur(x)} style={[s.chip, cur === x && s.chipon]}>
            <Text style={[s.chiptxt, cur === x && { color: G }]}>{x || 'All'} ({ctx.products.filter((p: Product) => p.cat === cat && (!x || p.sub === x)).length})</Text>
          </Pressable>
        ))}
      </ScrollView>
    </View>
  );
  return <Grid items={items} ctx={ctx} header={header} empty={`No listings in ${cur || catName(cat)} yet. Sellers will be able to post here soon.`} />;
}

function SearchScreen({ ctx, q }: any) {
  const words = q.toLowerCase().split(/\s+/).filter(Boolean);
  const items = ctx.products.filter((p: Product) => words.every((w: string) => (p.name + ' ' + p.sub + ' ' + p.description + ' ' + Object.values(p.specs || {}).join(' ')).toLowerCase().includes(w)));
  return <Grid items={items} ctx={ctx} header={<Text style={s.h1}>Results for “{q}”</Text>} empty="No products match. Try a shorter search." />;
}

function ProductScreen({ ctx, id }: any) {
  const p: Product | undefined = ctx.byId(id);
  const [qty, setQty] = useState('1');
  const [img, setImg] = useState(0);
  if (!p) return <Text style={s.empty}>This product is no longer available.</Text>;
  const st = ctx.settings as Settings;
  const n = Math.max(1, parseInt(qty || '1', 10) || 1);
  const waOne = `https://wa.me/${st.whatsapp}?text=` + encodeURIComponent(`Hello ${st.seller_name}, I found this on ${st.market_name} and would like a price quote:\n\n• ${p.name} × ${n}\n\nPlease send the price and delivery time.`);
  return (
    <ScrollView contentContainerStyle={{ paddingBottom: 40 }}>
      <View style={s.pimgw}>{p.images[img] ? <Image source={{ uri: imgUrl(p.images[img]) }} style={{ flex: 1 }} resizeMode="contain" /> : null}</View>
      {p.images.length > 1 ? (
        <ScrollView horizontal contentContainerStyle={{ gap: 8, padding: 12 }}>
          {p.images.map((u, k) => (
            <Pressable key={u} onPress={() => setImg(k)} style={[s.thumb, k === img && { borderColor: G }]}><Image source={{ uri: imgUrl(u) }} style={{ flex: 1 }} resizeMode="contain" /></Pressable>
          ))}
        </ScrollView>
      ) : null}
      <View style={{ padding: 14 }}>
        <Text style={s.ptitle}>{p.name}</Text>
        <Text style={s.csub}>{p.sub || catName(p.cat)}</Text>
        <Text style={[s.cprice, { fontSize: 22, marginTop: 6 }]}>{priceTxt(p)}</Text>
        {p.description ? <Text style={s.pdesc}>{p.description}</Text> : null}
        {Object.keys(p.specs || {}).length ? (
          <View style={s.specs}>{Object.entries(p.specs).map(([k, v]) => (
            <View key={k} style={s.srow}><Text style={s.sk}>{k}</Text><Text style={s.sv}>{String(v)}</Text></View>))}</View>
        ) : null}
        <View style={s.seller}><Text style={{ fontWeight: '800' }}>{st.seller_name}</Text><Text style={s.csub}>{st.address}</Text><Text style={s.csub}>{st.hours}</Text></View>
        <Text style={s.label}>Quantity</Text>
        <TextInput value={qty} onChangeText={setQty} keyboardType="number-pad" style={[s.input, { width: 110 }]} />
        <Pressable style={s.btnP} onPress={() => { ctx.addCart(p.id, n); Alert.alert('Added', 'Added to your quote list.'); }}><Text style={s.btnPt}>Add to quote list</Text></Pressable>
        <Pressable style={s.btnW} onPress={() => Linking.openURL(waOne)}><Text style={s.btnWt}>Ask on WhatsApp</Text></Pressable>
        <Pressable style={s.btnS} onPress={() => Linking.openURL('tel:' + st.phone)}><Text style={s.btnSt}>📞 Call {st.seller_name || 'the seller'}</Text></Pressable>
      </View>
    </ScrollView>
  );
}

function QuoteScreen({ ctx }: any) {
  const st = ctx.settings as Settings;
  const items: Item[] = ctx.cart.filter((c: Item) => ctx.byId(c.id));
  const [f, setF] = useState({ first: '', last: '', company: '', phone: '', email: '', location: '', city: '', notes: '' });
  const [pay, setPay] = useState('telebirr');
  const [pt, setPt] = useState<{ lat: number; lng: number } | null>(null);
  const [busy, setBusy] = useState(false);
  const [bad, setBad] = useState<string[]>([]);
  const set = (k: string) => (v: string) => setF(x => ({ ...x, [k]: v }));
  const setQ = (i: number, q: number) => ctx.setCart((c: Item[]) => c.map((x, k) => (k === i ? { ...x, q: Math.max(1, q) } : x)));
  const allPriced = items.length > 0 && items.every(c => ctx.byId(c.id).price != null);

  const locate = async () => {
    try {
      const { status } = await Location.requestForegroundPermissionsAsync();
      if (status !== 'granted') { Alert.alert('Location', 'Location permission was not given. You can type your area instead.'); return; }
      const l = await Location.getCurrentPositionAsync({});
      setPt({ lat: l.coords.latitude, lng: l.coords.longitude });
    } catch { Alert.alert('Location', 'Could not get your location. Please type your area instead.'); }
  };

  const send = async () => {
    const b: string[] = [];
    if (f.first.trim().length < 2) b.push('first'); if (f.last.trim().length < 2) b.push('last');
    if (!phoneOk(f.phone)) b.push('phone'); if (f.location.trim().length < 2) b.push('location'); if (f.city.trim().length < 2) b.push('city');
    if (f.email.trim() && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(f.email.trim())) b.push('email');
    setBad(b);
    if (b.length) { Alert.alert('Please check', 'Some details are missing or not correct. They are marked in red.'); return; }
    const payTxt = ({ telebirr: 'telebirr', bank: 'Bank transfer', cod: 'Payment on delivery' } as any)[pay];
    const lines = [
      `Hello ${st.seller_name}, I would like a price quote (sent from the ${st.market_name} app):`, '',
      ...items.map(c => { const p = ctx.byId(c.id); return `• ${p.name} × ${c.q}` + (p.price != null ? ` (${money(p.price)} each)` : ''); }), '',
      `Name: ${f.first.trim()} ${f.last.trim()}` + (f.company.trim() ? ` (${f.company.trim()})` : ''),
      `Phone: ${f.phone.trim()}` + (f.email.trim() ? ` · Email: ${f.email.trim()}` : ''),
      `Location: ${f.location.trim()}, ${f.city.trim()}, Ethiopia`,
      ...(pt ? [`Map: https://maps.google.com/?q=${pt.lat.toFixed(6)},${pt.lng.toFixed(6)}`] : []),
      `Preferred payment: ${payTxt}`,
      ...(f.notes.trim() ? [`Notes: ${f.notes.trim()}`] : []),
    ];
    const url = `https://wa.me/${st.whatsapp}?text=` + encodeURIComponent(lines.join('\n'));
    setBusy(true);
    try {
      await fetch(API + '?a=quote', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({
        name: `${f.first.trim()} ${f.last.trim()}`, company: f.company, phone: f.phone, email: f.email, location: f.location, city: f.city, country: 'Ethiopia',
        lat: pt?.lat ?? null, lng: pt?.lng ?? null, payment: payTxt, notes: f.notes, items: items.map(c => ({ id: c.id, qty: c.q })) }) });
    } catch {}
    setBusy(false);
    Linking.openURL(url);
    ctx.setCart([]);
    ctx.go({ name: 'sent', url, first: f.first.trim() });
  };

  if (!items.length) return (
    <View style={{ padding: 24 }}><Text style={s.h1}>Your quote list is empty</Text><Text style={s.csub}>Open a product and tap “Add to quote list”.</Text>
      <Pressable style={s.btnP} onPress={ctx.back}><Text style={s.btnPt}>Back to the market</Text></Pressable></View>
  );
  const inp = (k: string, ph: string, extra: any = {}) => (
    <TextInput value={(f as any)[k]} onChangeText={set(k)} placeholder={ph} placeholderTextColor="#999" style={[s.input, bad.includes(k) && { borderColor: ERR }]} {...extra} />
  );
  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView contentContainerStyle={{ padding: 14, paddingBottom: 60 }} keyboardShouldPersistTaps="handled">
        <Text style={s.h1n}>Request a quote</Text>
        <Text style={s.coup}>Send your list and {st.seller_name || 'the seller'} will reply with prices and delivery time.</Text>
        {items.map((c, i) => { const p = ctx.byId(c.id); return (
          <View key={c.id} style={s.qrow}>
            <View style={{ flex: 1 }}><Text style={{ fontWeight: '700' }} numberOfLines={2}>{p.name}</Text><Text style={s.csub}>{p.price != null ? money(p.price * c.q) : 'Price on request'}</Text></View>
            <Pressable style={s.qb} onPress={() => setQ(i, c.q - 1)}><Text style={s.qbt}>−</Text></Pressable>
            <Text style={{ minWidth: 30, textAlign: 'center', fontWeight: '800' }}>{c.q}</Text>
            <Pressable style={s.qb} onPress={() => setQ(i, c.q + 1)}><Text style={s.qbt}>+</Text></Pressable>
            <Pressable onPress={() => ctx.setCart((x: Item[]) => x.filter((_, k) => k !== i))}><Text style={{ color: ERR, fontWeight: '700', marginLeft: 8 }}>Remove</Text></Pressable>
          </View>); })}
        {allPriced ? <Text style={[s.cprice, { textAlign: 'right' }]}>Estimated total: {money(items.reduce((t, c) => t + (ctx.byId(c.id).price || 0) * c.q, 0))}</Text> : null}
        <Text style={s.h2n}>Your details</Text>
        {inp('company', 'Company / business name (optional)')}
        <View style={{ flexDirection: 'row', gap: 10 }}><View style={{ flex: 1 }}>{inp('first', 'First name *')}</View><View style={{ flex: 1 }}>{inp('last', 'Last name *')}</View></View>
        {inp('phone', 'Phone * e.g. 0911 234 567', { keyboardType: 'phone-pad' })}
        {inp('email', 'Email (optional)', { keyboardType: 'email-address', autoCapitalize: 'none' })}
        {inp('location', 'Location / area * (የቦታ ስም)')}
        {inp('city', 'City / Town *')}
        <Pressable style={s.btnS} onPress={locate}><Text style={s.btnSt}>{pt ? `📍 Location added (${pt.lat.toFixed(4)}, ${pt.lng.toFixed(4)})` : '📍 Add my current location (optional)'}</Text></Pressable>
        {inp('notes', 'Notes, e.g. voltage on site, installation needed', { multiline: true, style: [s.input, { height: 90, textAlignVertical: 'top' }] })}
        <Text style={s.h2n}>Preferred payment</Text>
        {[['telebirr', 'telebirr'], ['bank', 'Bank transfer'], ['cod', 'Payment on delivery']].map(([k, l]) => (
          <Pressable key={k} style={s.radio} onPress={() => setPay(k)}><View style={[s.rdot, pay === k && s.rdoton]} /><Text style={{ fontWeight: '600' }}>{l}</Text></Pressable>
        ))}
        <Pressable style={[s.place, busy && { opacity: 0.6 }]} onPress={send} disabled={busy}><Text style={s.placet}>{busy ? 'Sending…' : 'Send quote request on WhatsApp'}</Text></Pressable>
        <Text style={[s.csub, { marginTop: 8 }]}>This opens WhatsApp with your list ready to send. Prefer to talk? Call {st.phone}.</Text>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

function SentScreen({ ctx, url, first }: any) {
  return (
    <View style={{ padding: 24 }}>
      <Text style={s.h1n}>Almost done{first ? ', ' + first : ''}!</Text>
      <Text style={{ fontSize: 16, marginVertical: 10 }}>WhatsApp has opened with your quote request ready. <Text style={{ fontWeight: '800' }}>Press send in WhatsApp</Text> to deliver it.</Text>
      <Pressable style={s.btnW} onPress={() => Linking.openURL(url)}><Text style={s.btnWt}>Open WhatsApp again</Text></Pressable>
      <Pressable style={s.btnS} onPress={() => Linking.openURL('tel:' + ctx.settings.phone)}><Text style={s.btnSt}>📞 Call {ctx.settings.phone}</Text></Pressable>
      <Pressable style={s.btnP} onPress={() => { ctx.back(); ctx.back(); }}><Text style={s.btnPt}>Back to the market</Text></Pressable>
    </View>
  );
}

const s = StyleSheet.create({
  hrow: { flexDirection: 'row', alignItems: 'center', paddingHorizontal: 12, gap: 8 },
  hbtn: { width: 34, height: 34, borderRadius: 17, backgroundColor: 'rgba(255,255,255,.18)', alignItems: 'center', justifyContent: 'center' },
  htxt: { color: '#fff', fontSize: 26, lineHeight: 28, fontWeight: '700' },
  logo: { width: 34, height: 34, borderRadius: 8, backgroundColor: '#fff' },
  brand: { color: '#fff', fontWeight: '800', fontSize: 20, flex: 1 },
  qbtn: { flexDirection: 'row', alignItems: 'center', gap: 6, paddingVertical: 6, paddingHorizontal: 8 },
  qtxt: { color: '#fff', fontWeight: '700' },
  badge: { backgroundColor: Y, color: INK, borderRadius: 10, paddingHorizontal: 7, fontWeight: '800', overflow: 'hidden' },
  search: { flexDirection: 'row', backgroundColor: '#fff', borderRadius: 999, margin: 12, marginBottom: 12, padding: 4 },
  sinput: { flex: 1, paddingHorizontal: 14, fontSize: 16, color: INK },
  sbtn: { backgroundColor: INK, borderRadius: 999, paddingHorizontal: 18, justifyContent: 'center' },
  sbtxt: { color: '#fff', fontWeight: '700' },
  tibeb: { height: 10, flexDirection: 'row', backgroundColor: '#fffdf5', borderTopWidth: 1.5, borderBottomWidth: 1.5, borderColor: G, overflow: 'hidden', alignItems: 'center' },
  diamond: { width: 6, height: 6, transform: [{ rotate: '45deg' }], marginHorizontal: 4 },
  notice: { backgroundColor: Y, color: INK, textAlign: 'center', fontWeight: '700', padding: 6 },
  trust: { gap: 8, padding: 12, paddingBottom: 0 },
  tchip: { flexDirection: 'row', alignItems: 'center', gap: 6, backgroundColor: '#fff', borderColor: LINE, borderWidth: 1, borderRadius: 999, paddingHorizontal: 12, paddingVertical: 6 },
  ttxt: { fontWeight: '700', fontSize: 13 },
  h1: { fontSize: 22, fontWeight: '800', padding: 12, color: INK },
  h1n: { fontSize: 24, fontWeight: '800', color: INK },
  h2: { fontSize: 18, fontWeight: '800', paddingHorizontal: 12, marginTop: 18, marginBottom: 10, color: INK },
  h2n: { fontSize: 18, fontWeight: '800', marginTop: 18, marginBottom: 8, color: INK },
  ctile: { width: 112, minHeight: 104, backgroundColor: '#fff', borderRadius: 14, borderWidth: 1, borderColor: LINE, alignItems: 'center', justifyContent: 'center', padding: 8, gap: 4 },
  ctname: { fontWeight: '700', fontSize: 12.5, textAlign: 'center', color: INK },
  ctcount: { color: MUTE, fontSize: 12 },
  pop: { width: W * 0.55, backgroundColor: '#fff', borderRadius: 14, borderWidth: 1, borderColor: LINE, padding: 12 },
  popt: { fontWeight: '800', fontSize: 15, color: INK },
  popimg: { height: 130, marginTop: 8 },
  slide: { height: 300, backgroundColor: G, borderRadius: 14, padding: 18, paddingBottom: 34 },
  slsmall: { color: Y, fontWeight: '700' },
  sltitle: { color: '#fff', fontSize: 21, fontWeight: '800', marginTop: 4 },
  slbtn: { alignSelf: 'center', backgroundColor: Y, color: INK, fontWeight: '800', paddingHorizontal: 26, paddingVertical: 9, borderRadius: 999, overflow: 'hidden' },
  dots: { position: 'absolute', bottom: 10, left: 0, right: 0, flexDirection: 'row', justifyContent: 'center', gap: 6 },
  dot: { width: 8, height: 8, borderRadius: 4, backgroundColor: 'rgba(255,255,255,.5)' },
  doton: { width: 20, backgroundColor: '#fff' },
  card: { backgroundColor: '#fff', borderRadius: 14, borderWidth: 1, borderColor: LINE, overflow: 'hidden' },
  cimgw: { aspectRatio: 1, backgroundColor: '#fff' },
  cimg: { width: '100%', height: '100%' },
  tag: { position: 'absolute', left: 8, top: 8, backgroundColor: Y, color: INK, fontWeight: '700', fontSize: 12, paddingHorizontal: 8, borderRadius: 6, overflow: 'hidden' },
  ctitle: { fontSize: 14.5, color: INK, minHeight: 38 },
  csub: { color: MUTE, fontSize: 13 },
  cprice: { color: G, fontWeight: '800', fontSize: 16, marginTop: 4 },
  empty: { textAlign: 'center', color: MUTE, padding: 30, fontSize: 15 },
  chip: { borderWidth: 1, borderColor: LINE, backgroundColor: '#fff', borderRadius: 999, paddingHorizontal: 14, paddingVertical: 8 },
  chipon: { borderColor: G, borderWidth: 2 },
  chiptxt: { fontWeight: '700', color: INK },
  pimgw: { height: 300, backgroundColor: '#fff', borderBottomWidth: 1, borderColor: LINE },
  thumb: { width: 62, height: 62, borderRadius: 10, borderWidth: 2, borderColor: LINE, backgroundColor: '#fff', overflow: 'hidden' },
  ptitle: { fontSize: 22, fontWeight: '800', color: INK },
  pdesc: { fontSize: 15, lineHeight: 22, marginTop: 10, color: INK },
  specs: { marginTop: 12, borderTopWidth: 1, borderColor: LINE },
  srow: { flexDirection: 'row', paddingVertical: 8, borderBottomWidth: 1, borderColor: LINE, gap: 10 },
  sk: { width: '42%', color: MUTE, fontWeight: '600' },
  sv: { flex: 1, color: INK },
  seller: { borderWidth: 1, borderColor: LINE, borderRadius: 12, padding: 12, marginTop: 14, backgroundColor: '#fff' },
  label: { fontWeight: '700', marginTop: 14, marginBottom: 6 },
  input: { borderWidth: 1, borderColor: LINE, backgroundColor: '#fff', borderRadius: 12, paddingHorizontal: 14, paddingVertical: 10, fontSize: 16, marginBottom: 10, color: INK },
  btnP: { backgroundColor: G, borderRadius: 999, padding: 14, alignItems: 'center', marginTop: 12 },
  btnPt: { color: '#fff', fontWeight: '800', fontSize: 16 },
  btnW: { backgroundColor: '#1a9e4a', borderRadius: 999, padding: 14, alignItems: 'center', marginTop: 10 },
  btnWt: { color: '#fff', fontWeight: '800', fontSize: 16 },
  btnS: { backgroundColor: '#fff', borderWidth: 1, borderColor: LINE, borderRadius: 999, padding: 13, alignItems: 'center', marginTop: 10 },
  btnSt: { color: INK, fontWeight: '700', fontSize: 15 },
  coup: { backgroundColor: Y, padding: 12, borderRadius: 8, marginVertical: 10, color: INK },
  qrow: { flexDirection: 'row', alignItems: 'center', backgroundColor: '#fff', borderRadius: 12, borderWidth: 1, borderColor: LINE, padding: 10, marginBottom: 8, gap: 6 },
  qb: { width: 32, height: 32, borderRadius: 8, borderWidth: 1, borderColor: LINE, alignItems: 'center', justifyContent: 'center', backgroundColor: BG },
  qbt: { fontWeight: '800', fontSize: 18 },
  radio: { flexDirection: 'row', alignItems: 'center', gap: 10, paddingVertical: 10 },
  rdot: { width: 20, height: 20, borderRadius: 10, borderWidth: 2, borderColor: MUTE },
  rdoton: { borderColor: G, backgroundColor: G },
  place: { backgroundColor: Y, borderRadius: 999, padding: 16, alignItems: 'center', marginTop: 18 },
  placet: { color: INK, fontWeight: '800', fontSize: 17 },
});
