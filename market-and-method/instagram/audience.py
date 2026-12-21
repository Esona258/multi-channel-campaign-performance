"""Supplementary robustness check. No network, no post-level exports."""
from hashlib import md5, sha256
from io import BytesIO
import json
from pathlib import Path
import sys
import numpy as np
import pandas as pd

REQUIRED = ['user', 'post_time', 'IM_performance', 'comments', 'likes', 'followers', 'video', 'day_difference']
DIGEST = 'b8d14a83559371774b9490abd48bd919'


def validate(df):
    if df.empty or not set(REQUIRED).issubset(df):
        raise ValueError('Empty or incomplete schema')
    d = df[REQUIRED].copy()
    if d.isna().any().any() or d.user.str.strip().eq('').any():
        raise ValueError('Resolve missing fields first')
    if d.duplicated(['user', 'post_time']).any():
        raise ValueError('Investigate potential timestamp collisions. Do not deduplicate automatically.')
    d['time'] = pd.to_datetime(d.post_time, format='%Y-%m-%d_%H-%M-%S_UTC', utc=True)
    d['context'] = d.IM_performance.str.strip().str.lower()
    if not d.context.isin(['frontstage','backstage','offstage']).all():
        raise ValueError('Inspect original context mapping')
    for name in ['comments', 'likes', 'followers', 'day_difference','video']:
        x = pd.to_numeric(d[name], errors='raise')
        if not (np.isfinite(x) & x.ge(0) & x.mod(1).eq(0)).all():
            raise ValueError('Invalid count or flag in ' + name)
        d[name] = x
    if d.followers.eq(0).any() or not d.video.isin([0,1]).all():
        raise ValueError('Invalid denominator or format')
    d['comment_rate'] = d.comments * 1000 / d.followers
    d['like_rate'] = d.likes * 1000 / d.followers
    d['month'] = d.time.dt.strftime('%Y-%m')
    return d


def measure(d, metric='comment_rate', minimum=1, blocks=(), seed=20261217):
    # Context difference within matching blocks. Each artist receives equal weight.
    keys = ['user', *blocks]
    grp = d[d.context.isin(['backstage','frontstage'])].groupby(keys+['context'])[metric]
    med = grp.median().where(grp.size()>=minimum).unstack().reindex(columns=['backstage','frontstage'])
    delta = (med.backstage-med.frontstage).dropna()
    pairs = delta.groupby(level=0).median().to_numpy()
    n = len(pairs)
    result = dict(artists=n, excluded=int(d.user.nunique()-n), matched_blocks=len(delta),
                  median=None, interval95=None)
    if n:
        result['median'] = float(np.median(pairs))
    if n>=2:
        rng = np.random.default_rng(seed)
        z = np.median(rng.choice(pairs, (5000,n), replace=True),axis=1)
        result['interval95'] = np.percentile(z,[2.5,97.5]).tolist()
    return result


def report(d):
    s = d.comments+d.likes
    k = int(np.ceil(len(s)*0.01))
    counts = d.groupby('user').followers.median()
    size = pd.qcut(counts, 3, labels=False, duplicates='drop')
    return dict(posts=len(d), artists=d.user.nunique(), labels=d.context.value_counts().to_dict(),
                primary=measure(d), five_each=measure(d, minimum=5),
                same_format=measure(d, blocks=['video']), same_month=measure(d, blocks=['month']),
                joint=measure(d,blocks=['month','video']), raw_comments=measure(d,'comments'),
                likes_per_thousand=measure(d,'like_rate'), top_post_count=k,
                top_one_percent_share=float(s.nlargest(k).sum()/s.sum()) if s.sum()>0 else None,
                by_size={str(int(v)):measure(d[d.user.isin(size[size==v].index)])
                         for v in sorted(size.dropna().unique())},
                post_age_days_median=d.groupby('context').day_difference.median().to_dict())


def run(path):
    raw = Path(path).read_bytes()
    if md5(raw).hexdigest()!=DIGEST:
        raise ValueError('Version mismatch. Verify against S44 before reading.')
    d = validate(pd.read_csv(BytesIO(raw),sep=';',encoding='utf-8-sig'))
    dates = d.time.dt.strftime('%Y-%m-%d')
    if (len(d),d.user.nunique(),dates.min(),dates.max())!=(34811,309,'2023-02-06','2024-02-04'):
        raise ValueError('Source coverage mismatch')
    return {'sha256':sha256(raw).hexdigest(),**report(d)}


if __name__=='__main__':
    print(json.dumps(run(sys.argv[1]),indent=2,allow_nan=False,sort_keys=True))
