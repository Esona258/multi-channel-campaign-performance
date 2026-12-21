import unittest
import pandas as pd
import audience as a

def sample():
    # A has a +5 contrast and twice as many posts as B (-2). C has no pair.
    rows=[('A','Frontstage',1,1000),('A','Frontstage',3,1000),
          ('A','Backstage',7,1000),('A','Backstage',7,1000),
          ('B','Frontstage',4,2000),('B','Backstage',0,2000),('C','Offstage',100,3000)]
    return pd.DataFrame([[u,f'2023-02-0{i+1}_12-30-00_UTC',c,v,0,f,0,10] for i,(u,c,v,f) in enumerate(rows)],columns=a.REQUIRED)


class Validation(unittest.TestCase):
    def test_paired_median(self):
        r=a.report(a.validate(sample()))
        self.assertEqual(r['primary'],dict(artists=2,excluded=1,matched_blocks=2,median=1.5,interval95=[-2.,5.]))
        self.assertEqual(r['raw_comments']['median'],0.5)
        self.assertEqual(r['joint'],r['primary'])
        self.assertEqual(r['five_each']['median'],None)
        self.assertAlmostEqual(r['top_one_percent_share'],100/122)
        self.assertEqual(r,a.report(a.validate(sample().iloc[::-1])))
    def test_no_pairs(self):
        d=sample().iloc[6:]
        self.assertIsNone(a.measure(a.validate(d))['median'])
    def test_zero(self):
        d=sample()
        d['comments']=0
        r=a.report(a.validate(d))
        self.assertIsNone(r['top_one_percent_share'])
        self.assertEqual(r['primary']['median'],0)
    def test_blocking(self):
        d=sample()
        d.loc[4,'video']=1
        r=a.report(a.validate(d))
        self.assertEqual(r['same_format']['median'],5)
        self.assertIsNone(r['same_format']['interval95'])
    def test_reject(self):
        d=sample()
        for x in [d.iloc[:0],pd.concat([d,d.iloc[:1]]),d.assign(followers=0),d.assign(video=2),
                  d.assign(likes=-1),d.assign(comments=None),d.assign(post_time='bad'),d.assign(IM_performance='other')]:
            with self.subTest():
                with self.assertRaises(ValueError): a.validate(x)
        with self.assertRaises(ValueError): a.run(__file__)


if __name__=='__main__': unittest.main()
