"""Builds the worldwide jobs index for the Job Search AI app.

Sources are public, key-less job feeds that employers publish for embedding:
Greenhouse, Lever, Ashby, SmartRecruiters, Workable and Recruitee job boards,
plus open feeds (Arbeitnow, Remotive, Jobicy, Himalayas, Remote OK, The Muse)
and jobs.maelumatii.com. Every job keeps a link to the original ad.

Output (directory given as argv[1]):
  v1/meta.json              counts per country and source, build time
  v1/c/<CC>.json            compact job list per country (REMOTE = remote only)
  v1/d/<CC>/<n>.json        job descriptions, bucketed by crc32(id) % buckets
  v1/boards.json            boards that returned jobs (feeds the next run)
"""
import concurrent.futures as cf
import datetime as dt
import html
import json
import math
import os
import re
import sys
import threading
import time
import zlib
from collections import Counter, defaultdict

import requests

OUT = sys.argv[1] if len(sys.argv) > 1 else 'out'
HERE = os.path.dirname(os.path.abspath(__file__))
MAX_AGE_DAYS = 75
DESC_MAX = 6000
UA = 'JobSearchAI-Index/1.0 (+https://github.com/SaadZaghloul22/gold; jobs app index)'
session_local = threading.local()


def sess():
    s = getattr(session_local, 's', None)
    if s is None:
        s = requests.Session()
        s.headers.update({'User-Agent': UA, 'Accept': 'application/json'})
        session_local.s = s
    return s


def get_json(url, tries=2, timeout=25):
    for i in range(tries):
        try:
            r = sess().get(url, timeout=timeout)
            if r.status_code == 200:
                return r.json()
            if r.status_code in (404, 410, 401, 403, 400):
                return None
            if r.status_code == 429:
                time.sleep(5 + 10 * i)
        except Exception:
            time.sleep(1 + i)
    return None


# ---------------------------------------------------------------- geography
import pycountry  # noqa: E402
import geonamescache  # noqa: E402

COUNTRY_NAMES = {}
for c in pycountry.countries:
    for n in {c.name, getattr(c, 'common_name', None), getattr(c, 'official_name', None)}:
        if n:
            COUNTRY_NAMES[n.lower()] = c.alpha_2
EXTRA = {
    'usa': 'US', 'u.s.': 'US', 'u.s.a.': 'US', 'united states of america': 'US', 'us': 'US', 'america': 'US',
    'uk': 'GB', 'u.k.': 'GB', 'england': 'GB', 'scotland': 'GB', 'wales': 'GB', 'northern ireland': 'GB', 'great britain': 'GB', 'britain': 'GB',
    'uae': 'AE', 'u.a.e': 'AE', 'u.a.e.': 'AE', 'emirates': 'AE', 'ksa': 'SA', 'saudi': 'SA', 'kingdom of saudi arabia': 'SA',
    'south korea': 'KR', 'korea': 'KR', 'russia': 'RU', 'vietnam': 'VN', 'viet nam': 'VN', 'czech republic': 'CZ', 'czechia': 'CZ',
    'turkey': 'TR', 'türkiye': 'TR', 'turkiye': 'TR', 'taiwan': 'TW', 'iran': 'IR', 'syria': 'SY', 'bolivia': 'BO', 'venezuela': 'VE',
    'tanzania': 'TZ', 'moldova': 'MD', 'laos': 'LA', 'holland': 'NL', 'the netherlands': 'NL', 'deutschland': 'DE', 'españa': 'ES',
    'méxico': 'MX', 'brasil': 'BR', 'italia': 'IT', 'österreich': 'AT', 'schweiz': 'CH', 'suisse': 'CH', 'belgique': 'BE', 'polska': 'PL',
    'hong kong sar': 'HK', 'macau': 'MO', 'palestine': 'PS', "côte d'ivoire": 'CI', 'ivory coast': 'CI', 'kosovo': 'XK',
    'egypt': 'EG', 'kuwait': 'KW', 'qatar': 'QA', 'bahrain': 'BH', 'oman': 'OM', 'jordan': 'JO', 'lebanon': 'LB', 'iraq': 'IQ',
    'morocco': 'MA', 'tunisia': 'TN', 'algeria': 'DZ', 'libya': 'LY', 'sudan': 'SD', 'yemen': 'YE', 'pakistan': 'PK', 'india': 'IN',
}
COUNTRY_NAMES.update(EXTRA)
ISO2 = {c.alpha_2 for c in pycountry.countries} | {'XK'}
ISO3 = {c.alpha_3: c.alpha_2 for c in pycountry.countries}
US_STATES = {s.code.split('-')[1]: s.name.lower() for s in pycountry.subdivisions.get(country_code='US')}
US_STATE_NAMES = {v: k for k, v in US_STATES.items()}
CA_PROV = {s.code.split('-')[1]: s.name.lower() for s in pycountry.subdivisions.get(country_code='CA')}
CA_PROV_NAMES = {v: k for k, v in CA_PROV.items()}
AU_STATES = {s.code.split('-')[1]: s.name.lower() for s in pycountry.subdivisions.get(country_code='AU')}

gc = geonamescache.GeonamesCache(min_city_population=15000)
CITY = {}
for c in gc.get_cities().values():
    for n in [c['name']] + [a for a in c.get('alternatenames', []) if a and a.isascii() and len(a) > 3][:6]:
        k = n.lower()
        if k not in CITY or c['population'] > CITY[k][1]:
            CITY[k] = (c['countrycode'], c['population'])
# common short forms
CITY.update({'nyc': ('US', 9e6), 'sf': ('US', 9e5), 'san francisco bay area': ('US', 9e6), 'bay area': ('US', 9e6), 'silicon valley': ('US', 9e6),
             'greater london': ('GB', 9e6), 'dubai': ('AE', 3e6), 'abu dhabi': ('AE', 1.5e6), 'riyadh': ('SA', 7e6), 'jeddah': ('SA', 4e6),
             'doha': ('QA', 2e6), 'bengaluru': ('IN', 8e6), 'bangalore': ('IN', 8e6), 'gurgaon': ('IN', 1e6), 'gurugram': ('IN', 1e6)})
REMOTE_WORDS = re.compile(r'\b(remote|anywhere|worldwide|work from home|wfh|distributed|global)\b', re.I)
SPLIT = re.compile(r'\s*(?:[,;/|()\-–—•·]|\bor\b|\band\b)\s*', re.I)


def country_of(text, hint=''):
    """Best-effort ISO2 country for a free-text location; '' when unknown."""
    if hint:
        h = hint.strip()
        if len(h) == 2 and h.upper() in ISO2:
            return 'GB' if h.upper() == 'UK' else h.upper()
        if len(h) == 3 and h.upper() in ISO3:
            return ISO3[h.upper()]
        c = COUNTRY_NAMES.get(h.lower())
        if c:
            return c
    if not text:
        return ''
    t = text.strip()
    low = t.lower()
    if low in COUNTRY_NAMES:
        return COUNTRY_NAMES[low]
    parts = [p for p in SPLIT.split(t) if p and p.strip()]
    # last parts usually hold the country
    for p in reversed(parts):
        q = p.strip().lower().strip('.')
        if q in COUNTRY_NAMES:
            return COUNTRY_NAMES[q]
        if len(q) == 2 and q.upper() in US_STATES and len(parts) > 1:
            return 'US'
        if q in US_STATE_NAMES:
            return 'US'
        if q in CA_PROV_NAMES or (len(q) == 2 and q.upper() in CA_PROV and len(parts) > 1 and 'canada' in low):
            return 'CA'
        if len(q) == 3 and q.upper() in ISO3 and p.strip().isupper():
            return ISO3[q.upper()]
        if len(q) == 2 and q.upper() in ISO2 and p.strip().isupper() and len(parts) > 1:
            return q.upper()
    for p in parts:
        q = p.strip().lower().strip('.')
        if q in CITY:
            return CITY[q][0]
    for name, code in COUNTRY_NAMES.items():
        if len(name) > 4 and re.search(r'\b' + re.escape(name) + r'\b', low):
            return code
    return ''


def city_of(text):
    if not text:
        return ''
    parts = [p.strip() for p in SPLIT.split(text) if p and p.strip()]
    for p in parts:
        if p.lower() in CITY:
            return p
    return parts[0][:40] if parts and parts[0].lower() not in COUNTRY_NAMES and not REMOTE_WORDS.search(parts[0]) else ''


# ---------------------------------------------------------------- text
BLOCK = re.compile(r'<\s*(br|/p|/div|/li|/h[1-6]|/tr|/ul|/ol)\b[^>]*>', re.I)
LI = re.compile(r'<\s*li\b[^>]*>', re.I)
TAG = re.compile(r'<[^>]+>')
SCRIPT = re.compile(r'<\s*(script|style)[^>]*>[\s\S]*?<\s*/\s*\1\s*>', re.I)


def to_text(s, limit=DESC_MAX):
    if not s:
        return ''
    if '&lt;' in s and '<' not in s[:200]:
        s = html.unescape(s)
    s = SCRIPT.sub('', s)
    s = LI.sub('\n• ', s)
    s = BLOCK.sub('\n', s)
    s = TAG.sub('', s)
    s = html.unescape(s).replace('\xa0', ' ')
    lines = [re.sub(r'[ \t\r]+', ' ', l).strip() for l in s.split('\n')]
    out = re.sub(r'\n{3,}', '\n\n', '\n'.join(lines)).strip()
    return out[:limit]


CATS = [
    ('tech', r'software|developer|engineer(ing)? manager|devops|data (scien|engineer|analyst)|machine learning|\bml\b|\bai\b|frontend|front-end|backend|back-end|full[- ]?stack|\bit\b|cloud|security|cyber|network|sre|qa engineer|mobile|ios|android|programmer|architect.*(software|cloud|solution)|database|sysadmin|product manager|product owner|scrum'),
    ('healthcare', r'nurse|nursing|physician|doctor|medical|clinic|pharmac|dental|dentist|therap|health|patient|surgeon|radiolog|laborator|caregiver|psychiatr|psycholog|anesthe|midwi'),
    ('finance', r'account|finance|financial|audit|tax|payroll|treasury|controller|bookkeep|credit|risk|compliance|actuar|invest|banking|bank'),
    ('sales', r'sales|account executive|business development|\bbdr\b|\bsdr\b|account manager|retail|store manager|merchandis|cashier'),
    ('marketing', r'marketing|seo|content|social media|brand|communications|copywriter|growth|public relations|\bpr\b|campaign'),
    ('design', r'design|ux|ui\b|graphic|creative|illustrat|animator|art director|video edit'),
    ('engineering', r'engineer|mechanical|electrical|civil|structural|construction|mep|hvac|technician|maintenance|site manager|surveyor|project engineer|manufactur|production|quality|hse|safety|plant|operator|welder|electrician'),
    ('hospitality', r'hotel|chef|cook|kitchen|restaurant|waiter|waitress|barista|housekeep|front desk|guest|hospitality|food|beverage|steward|concierge|bartender'),
    ('logistics', r'logistic|supply chain|warehouse|driver|delivery|procurement|purchas|buyer|inventory|shipping|freight|fleet|courier|dispatch'),
    ('hr', r'\bhr\b|human resources|recruit|talent|people (partner|operations)|hrbp'),
    ('admin', r'admin|assistant|secretary|receptionist|office manager|clerk|coordinator|data entry|customer (service|support|success)|call center|support specialist'),
    ('education', r'teacher|tutor|lecturer|professor|instructor|education|school|trainer|curriculum'),
    ('beauty', r'beauty|salon|hair|stylist|barber|spa|nail|makeup|cosmet|esthetic'),
    ('legal', r'legal|lawyer|attorney|paralegal|counsel'),
]
CATS = [(k, re.compile(p, re.I)) for k, p in CATS]


def category(title, extra=''):
    for k, rx in CATS:
        if rx.search(title):
            return k
    for k, rx in CATS:
        if extra and rx.search(extra):
            return k
    return 'other'


def jtype(*vals):
    v = ' '.join(x for x in vals if x).lower()
    if not v:
        return ''
    if 'intern' in v or 'trainee' in v or 'graduate program' in v or 'apprentice' in v:
        return 'I'
    if 'part' in v:
        return 'P'
    if 'contract' in v or 'temporary' in v or 'temp' in v or 'freelance' in v or 'fixed' in v:
        return 'C'
    if 'full' in v or 'permanent' in v or 'regular' in v:
        return 'F'
    return ''


def day(v):
    if v is None or v == '':
        return ''
    try:
        if isinstance(v, (int, float)):
            x = v / 1000 if v > 1e11 else v
            return dt.datetime.fromtimestamp(x, dt.timezone.utc).strftime('%Y-%m-%d')
        s = str(v).strip()
        m = re.match(r'(\d{4}-\d{2}-\d{2})', s)
        if m:
            return m.group(1)
        for f in ('%a, %d %b %Y %H:%M:%S %z', '%d %b %Y'):
            try:
                return dt.datetime.strptime(s, f).strftime('%Y-%m-%d')
            except ValueError:
                pass
    except Exception:
        pass
    return ''


def job(src, sid, title, company, url, loc='', country='', remote=False, typ='', date='', desc='', board=''):
    title = html.unescape(re.sub(r'\s+', ' ', title or '')).strip()
    company = html.unescape(re.sub(r'\s+', ' ', company or '')).strip()
    if not title or not url or not url.startswith('http'):
        return None
    loc = html.unescape(re.sub(r'\s+', ' ', loc or '')).strip()
    cc = country_of(loc, country)
    is_remote = bool(remote) or bool(REMOTE_WORDS.search(loc)) or bool(re.search(r'\bremote\b', title, re.I))
    return {
        'i': f'{src}-{sid}'[:120], 't': title[:160], 'c': company[:80], 'l': loc[:90], 'k': cc,
        'r': 1 if is_remote else 0, 'y': typ, 'p': date, 'u': url, 'g': category(title, desc[:400] if desc else ''),
        's': src, 'd': to_text(desc) if desc else '', 'b': board,
    }


# ---------------------------------------------------------------- ATS boards
def greenhouse(token):
    d = get_json(f'https://boards-api.greenhouse.io/v1/boards/{token}/jobs?content=true', timeout=40)
    if not d or not isinstance(d.get('jobs'), list):
        return None
    name = token
    meta = get_json(f'https://boards-api.greenhouse.io/v1/boards/{token}') or {}
    name = meta.get('name') or token
    out = []
    for e in d['jobs']:
        loc = (e.get('location') or {}).get('name', '')
        offices = e.get('offices') or []
        hint = ''
        if offices and isinstance(offices[0], dict):
            hint = ''
            if not loc:
                loc = offices[0].get('location') or offices[0].get('name') or ''
        out.append(job('gh', f"{token}-{e.get('id')}", e.get('title'), name, e.get('absolute_url'), loc, hint,
                       date=day(e.get('first_published') or e.get('updated_at')), desc=e.get('content') or '', board=token))
    return out


def lever(co):
    d = get_json(f'https://api.lever.co/v0/postings/{co}?mode=json', timeout=40)
    if not isinstance(d, list):
        return None
    out = []
    for e in d:
        cat = e.get('categories') or {}
        desc = (e.get('descriptionPlain') or '') + '\n\n' + '\n\n'.join(
            f"{l.get('text','')}\n{to_text(l.get('content',''))}" for l in (e.get('lists') or []) if isinstance(l, dict))
        out.append(job('lever', f"{co}-{e.get('id')}", e.get('text'), co.replace('-', ' ').title(), e.get('hostedUrl'),
                       cat.get('location') or '', e.get('country') or '', remote=(e.get('workplaceType') == 'remote'),
                       typ=jtype(cat.get('commitment')), date=day(e.get('createdAt')), desc=desc, board=co))
    return out


def ashby(org):
    d = get_json(f'https://api.ashbyhq.com/posting-api/job-board/{org}', timeout=40)
    if not d or not isinstance(d.get('jobs'), list):
        return None
    out = []
    for e in d['jobs']:
        if e.get('isListed') is False:
            continue
        addr = ((e.get('address') or {}).get('postalAddress') or {})
        loc = e.get('location') or ', '.join(x for x in [addr.get('addressLocality'), addr.get('addressCountry')] if x)
        out.append(job('ashby', f"{org}-{e.get('id')}", e.get('title'), org.replace('-', ' ').title(), e.get('jobUrl') or e.get('applyUrl'),
                       loc, addr.get('addressCountry') or '', remote=e.get('isRemote') or e.get('workplaceType') == 'Remote',
                       typ=jtype(e.get('employmentType')), date=day(e.get('publishedAt')), desc=e.get('descriptionHtml') or e.get('descriptionPlain') or '', board=org))
    return out


def smartrecruiters(co):
    out, offset = [], 0
    while offset < 2000:
        d = get_json(f'https://api.smartrecruiters.com/v1/companies/{co}/postings?limit=100&offset={offset}', timeout=40)
        if not d or not isinstance(d.get('content'), list):
            return out if offset else None
        for e in d['content']:
            loc = e.get('location') or {}
            ltxt = ', '.join(x for x in [loc.get('city'), loc.get('region'), (loc.get('country') or '').upper()] if x)
            out.append(job('sr', f"{co}-{e.get('id')}", e.get('name'), (e.get('company') or {}).get('name') or co,
                           f"https://jobs.smartrecruiters.com/{co}/{e.get('id')}", ltxt, loc.get('country') or '', remote=loc.get('remote'),
                           typ=jtype((e.get('typeOfEmployment') or {}).get('label')), date=day(e.get('releasedDate')), board=co))
        total = d.get('totalFound') or 0
        offset += 100
        if offset >= total:
            break
    return out


def workable(sub):
    d = get_json(f'https://apply.workable.com/api/v1/widget/accounts/{sub}?details=true', timeout=40)
    if not d or not isinstance(d.get('jobs'), list):
        return None
    name = d.get('name') or sub
    out = []
    for e in d['jobs']:
        locs = e.get('locations') or []
        l0 = locs[0] if locs and isinstance(locs[0], dict) else {}
        city = e.get('city') or l0.get('city') or ''
        ctry = e.get('country') or l0.get('country') or ''
        code = l0.get('countryCode') or e.get('country_code') or ''
        out.append(job('wk', f"{sub}-{e.get('shortcode')}", e.get('title'), name, e.get('url') or e.get('application_url') or f"https://apply.workable.com/{sub}/j/{e.get('shortcode')}/",
                       ', '.join(x for x in [city, ctry] if x), code or ctry, remote=e.get('telecommuting'),
                       typ=jtype(e.get('employment_type')), date=day(e.get('published_on') or e.get('created_at')), desc=e.get('description') or '', board=sub))
    return out


def recruitee(co):
    d = get_json(f'https://{co}.recruitee.com/api/offers/', timeout=40)
    if not d or not isinstance(d.get('offers'), list):
        return None
    out = []
    for e in d['offers']:
        desc = (e.get('description') or '') + '\n' + (e.get('requirements') or '')
        out.append(job('rc', f"{co}-{e.get('id')}", e.get('title'), e.get('company_name') or co, e.get('careers_url') or e.get('careers_apply_url'),
                       e.get('location') or ', '.join(x for x in [e.get('city'), e.get('country')] if x), e.get('country_code') or '',
                       remote=e.get('remote'), typ=jtype(e.get('employment_type_code')), date=day(e.get('published_at') or e.get('created_at')), desc=desc, board=co))
    return out


BOARDS = {'gh': greenhouse, 'lever': lever, 'ashby': ashby, 'sr': smartrecruiters, 'wk': workable, 'rc': recruitee}


# ---------------------------------------------------------------- open feeds
def feed_arbeitnow():
    out = []
    for page in range(1, 40):
        d = get_json(f'https://www.arbeitnow.com/api/job-board-api?page={page}')
        if not d or not d.get('data'):
            break
        for e in d['data']:
            out.append(job('an', e.get('slug'), e.get('title'), e.get('company_name'), e.get('url'), e.get('location') or '',
                           '' if e.get('remote') else 'DE' if not country_of(e.get('location') or '') else '', remote=e.get('remote'),
                           typ=jtype(' '.join(e.get('job_types') or [])), date=day(e.get('created_at')), desc=e.get('description') or ''))
    return out


def feed_remotive():
    d = get_json('https://remotive.com/api/remote-jobs', timeout=60) or {}
    return [job('rm', e.get('id'), e.get('title'), e.get('company_name'), e.get('url'), e.get('candidate_required_location') or 'Remote', '',
                remote=True, typ=jtype(e.get('job_type')), date=day(e.get('publication_date')), desc=e.get('description') or '')
            for e in d.get('jobs', [])]


def feed_jobicy():
    d = get_json('https://jobicy.com/api/v2/remote-jobs?count=100', timeout=60) or {}
    return [job('jcy', e.get('id'), html.unescape(e.get('jobTitle') or ''), html.unescape(e.get('companyName') or ''), e.get('url'), e.get('jobGeo') or 'Remote', '',
                remote=True, typ=jtype(' '.join(e.get('jobType') or [])), date=day(e.get('pubDate')), desc=e.get('jobDescription') or '')
            for e in d.get('jobs', [])]


def feed_himalayas():
    out = []
    for off in range(0, 3000, 20):
        d = get_json(f'https://himalayas.app/jobs/api?limit=20&offset={off}')
        if not d or not d.get('jobs'):
            break
        for e in d['jobs']:
            locs = e.get('locationRestrictions') or []
            out.append(job('hm', e.get('guid') or e.get('applicationLink'), e.get('title'), e.get('companyName'), e.get('applicationLink'),
                           ', '.join(locs) if locs else 'Remote', '', remote=True, typ=jtype(e.get('employmentType')),
                           date=day(e.get('pubDate')), desc=e.get('description') or ''))
        time.sleep(0.3)
    return out


def feed_remoteok():
    d = get_json('https://remoteok.com/api', timeout=60) or []
    return [job('rok', e.get('id'), e.get('position'), e.get('company'), e.get('url'), e.get('location') or 'Remote', '',
                remote=True, date=day(e.get('date')), desc=e.get('description') or '')
            for e in d if isinstance(e, dict) and e.get('position')]


def feed_muse():
    out = []
    for page in range(0, 100):
        d = get_json(f'https://www.themuse.com/api/public/jobs?page={page}')
        if not d or not d.get('results'):
            break
        for e in d['results']:
            locs = [l.get('name', '') for l in e.get('locations') or []]
            loc = locs[0] if locs else ''
            out.append(job('muse', e.get('id'), e.get('name'), (e.get('company') or {}).get('name'), (e.get('refs') or {}).get('landing_page'),
                           loc, '', remote='flexible / remote' in ' '.join(locs).lower(), typ=jtype(e.get('type')),
                           date=day(e.get('publication_date')), desc=e.get('contents') or ''))
        time.sleep(0.4)
    return out


GULF = {'الإمارات': 'AE', 'السعودية': 'SA', 'قطر': 'QA', 'الكويت': 'KW', 'البحرين': 'BH', 'عُمان': 'OM', 'عمان': 'OM'}


def feed_fursa():
    """jobs.maelumatii.com: Gulf jobs; descriptions stay on the site's job pages."""
    d = get_json('https://jobs.maelumatii.com/jobs-index.json', timeout=60) or []
    out = []
    for e in d:
        i = e.get('i') or ''
        if not i or i.startswith('jcy-'):
            continue
        cc = GULF.get(e.get('k') or '', '')
        x = job('fursa', i, e.get('t'), e.get('c'), f'https://jobs.maelumatii.com/jobs/{i}', e.get('l') or '', cc,
                remote=(e.get('y') == 'عن بعد'), typ={'دوام كامل': 'F', 'دوام جزئي': 'P', 'عقد': 'C', 'تدريب': 'I'}.get(e.get('y'), ''), date=e.get('p') or '')
        if x:
            x['k'] = cc or x['k']
            x['g'] = e.get('g') or x['g']
            if e.get('ta'):
                x['ta'] = e['ta']
            out.append(x)
    return out


FEEDS = {'an': feed_arbeitnow, 'rm': feed_remotive, 'jcy': feed_jobicy, 'hm': feed_himalayas, 'rok': feed_remoteok, 'muse': feed_muse, 'fursa': feed_fursa}


# ---------------------------------------------------------------- main
def main():
    t0 = time.time()
    seeds = json.load(open(os.path.join(HERE, 'seeds.json')))
    prev = {}
    pb = os.path.join(OUT, 'v1', 'boards.json')
    if os.path.exists(pb):
        prev = json.load(open(pb))
    tasks = []
    for src, names in seeds.items():
        if src in BOARDS:
            for n in sorted(set(names) | set(prev.get(src, []))):
                tasks.append((src, n))
    print(f'{len(tasks)} boards', flush=True)
    jobs, alive, stats = [], defaultdict(list), Counter()
    with cf.ThreadPoolExecutor(48) as ex:
        futs = {ex.submit(BOARDS[s], n): (s, n) for s, n in tasks}
        futs.update({ex.submit(f): ('feed', k) for k, f in FEEDS.items()})
        for i, f in enumerate(cf.as_completed(futs)):
            s, n = futs[f]
            try:
                r = f.result()
            except Exception as e:
                print('FAIL', s, n, e, flush=True)
                continue
            if r:
                r = [x for x in r if x]
                if s != 'feed' and r:
                    alive[s].append(n)
                jobs.extend(r)
                stats[n if s == 'feed' else s] += len(r)
            if i % 200 == 0:
                print(f'{i}/{len(futs)} {len(jobs)} jobs {int(time.time()-t0)}s', flush=True)
    cutoff = (dt.date.today() - dt.timedelta(days=MAX_AGE_DAYS)).isoformat()
    seen, keep = set(), []
    for j in sorted(jobs, key=lambda x: x['p'] or '0000', reverse=True):
        if j['p'] and j['p'] < cutoff:
            continue
        key = (j['t'].lower(), j['c'].lower(), (j['l'] or '').lower()[:30])
        if key in seen:
            continue
        seen.add(key)
        if not j['k']:
            j['k'] = 'REMOTE' if j['r'] else 'XX'
        keep.append(j)
    by = defaultdict(list)
    for j in keep:
        by[j['k']].append(j)
        if j['r'] and j['k'] != 'REMOTE':
            by['REMOTE'].append(j)
    root = os.path.join(OUT, 'v1')
    for sub in ('c', 'd'):
        os.makedirs(os.path.join(root, sub), exist_ok=True)
    counts = {}
    for cc, lst in by.items():
        if cc == 'XX':
            continue
        nb = max(1, math.ceil(len(lst) / 120))
        buckets = defaultdict(dict)
        rows = []
        for j in lst:
            row = {k: j[k] for k in ('i', 't', 'c', 'l', 'y', 'p', 'u', 'g', 's') if j.get(k)}
            if j['r']:
                row['r'] = 1
            if j.get('ta'):
                row['ta'] = j['ta']
            if cc == 'REMOTE' and j['k'] not in ('REMOTE', 'XX'):
                row['k'] = j['k']
            rows.append(row)
            if j['d'] and cc == j['k']:
                buckets[zlib.crc32(j['i'].encode()) % nb][j['i']] = j['d']
        counts[cc] = len(rows)
        json.dump({'n': nb, 'jobs': rows}, open(os.path.join(root, 'c', f'{cc}.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
        if cc != 'REMOTE':
            os.makedirs(os.path.join(root, 'd', cc), exist_ok=True)
            for b, m in buckets.items():
                json.dump(m, open(os.path.join(root, 'd', cc, f'{b}.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
    # remote-only jobs keep descriptions under d/REMOTE
    rem = [j for j in by.get('REMOTE', []) if j['k'] == 'REMOTE']
    nb = max(1, math.ceil(len(by.get('REMOTE', [])) / 120))
    os.makedirs(os.path.join(root, 'd', 'REMOTE'), exist_ok=True)
    rb = defaultdict(dict)
    for j in rem:
        if j['d']:
            rb[zlib.crc32(j['i'].encode()) % nb][j['i']] = j['d']
    for b, m in rb.items():
        json.dump(m, open(os.path.join(root, 'd', 'REMOTE', f'{b}.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
    meta = {'updated': dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%dT%H:%MZ'), 'total': len(keep), 'countries': dict(sorted(counts.items(), key=lambda x: -x[1])),
            'sources': dict(stats), 'unknown_country': len(by.get('XX', [])), 'boards': {k: len(v) for k, v in alive.items()}}
    json.dump(meta, open(os.path.join(root, 'meta.json'), 'w'), ensure_ascii=False, indent=1)
    json.dump({k: sorted(v) for k, v in alive.items()}, open(pb, 'w'))
    unk = Counter(j['l'] for j in by.get('XX', []))
    print('UNKNOWN locations:', unk.most_common(60))
    print(json.dumps(meta, indent=1)[:3000])
    print(f'done in {int(time.time()-t0)}s')


if __name__ == '__main__':
    main()
