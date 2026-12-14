# 臨床研究論文モード

和文・英文の臨床研究論文（観察研究、RCT、target trial emulation、メタ解析、症例集積）を書く・推敲するときの規則。SKILL.md のコアルールに加えて適用する。

目次
1. 共通原則
2. 和文の規則
3. 英文の規則
4. セクション別
5. 提出前チェック

## 1. 共通原則

- 一段落一主張（パラグラフ・ライティング）。段落の1文目で主張を書き、残りで根拠を書く。
- データは数値で示し、意義づけを付けない。「HRは0.65であった」で止める。「心血管保護効果の可能性を示唆している」を続けない。
- 読者に何を思うべきか言わない。証拠を並べる。
- 他者の主張には具体的な引用を付ける。「〜とされている」「多くの研究が」は使わない。「Smith et al.（2023）は〜と報告した」。
- 限界の後に救済文を付けない。「にもかかわらず本研究は重要な知見を提供した」「Despite these limitations, this study provides important insights」は書かない。
- 自己評価しない。「本研究は重要な示唆を与える」「this study makes an important contribution」は書かない。
- 結語や要約を「まとめると」「以上より」「In summary」「In conclusion」で始めない。
- 「今後のさらなる検討が望まれる」「Further research is needed」を単独の結語にしない。何を、どの集団で、どの設計で見るべきかを書く。
- 全角ダッシュ・em dash を使わない。挿入は（）かカンマ。
- 3つ組を強制しない。太字コロン箇条書きを使わない。

## 2. 和文の規則

文体
- である調で統一する。
- 一人称は「われわれ」または「本研究」。「筆者ら」も可。
- 受動態を基本とする（「〜が測定された」「〜が観察された」）。stop-slop系の「受動態禁止」はこのモードでは適用しない。

禁止語彙
- 重要な、重要性、意義深い、画期的な、革新的な
- 示唆に富む、注目される、注目すべき、今後の展開が注目される
- 浮き彫りにする、浮き彫りとなった
- 「さらに」「加えて」「また」を連続して文頭に使う
- 〜という観点から、〜に資するものである
- 興味深いことに、注目すべきことに（結果に書かない）

禁止パターン
- 意義づけの付け足し: 「発生率はA群12.3%、B群8.7%であり、その差の大きさが本介入の有用性を示している」→「発生率はA群12.3%、B群8.7%であった」
- 回りくどい繋辞: 「本薬剤は〜の新たな選択肢としての役割を果たしている」→「本薬剤は〜の新たな選択肢である」
- 付け足し構文: 「HbA1cは有意に低下しており、本薬剤の有用性を示している」→「HbA1cは有意に低下した（p<0.001）」
- 全角ダッシュ: 「SGLT2阻害薬——比較的新しい薬剤クラス——は」→「SGLT2阻害薬（比較的新しい薬剤クラス）は」

## 3. 英文の規則

Vocabulary to avoid
- additionally, align with, bolstered, crucial, delve, emphasizing, enduring, enhance, fostering, garner, highlight (verb), interplay, intricate/intricacies, key (adjective), landscape (abstract), meticulous/meticulously, pivotal, showcase, tapestry (abstract), testament, underscore (verb), valuable, vibrant
- stands as, serves as, marks a, represents a (use is/are)
- interestingly, notably, importantly (in Results)

Patterns to avoid
- Participial commentary after data: "The HR was 0.65, highlighting the cardioprotective potential." → "The HR was 0.65."
- "not only X, but also Y"; "not X, but Y"
- "evolving landscape", "indelible mark", "setting the stage for", "contributing to the broader"
- Rule of three forced onto adjectives
- Em dashes for emphasis
- Vague attribution: "Experts have noted" → "Smith et al. (2023) reported"
- Redemptive sentence after limitations
- Self-evaluation: "this study serves as a landmark"

Acceptable
- Ending the Introduction with "The aim of this study was to..."
- "A statistically significant difference was observed (p<0.001)." with nothing after it.
- Passive voice for methods and results.

## 4. セクション別

緒言 / Introduction
- 疾患の負担は疫学データ（罹患率、死亡率、医療費）で示す。「重要な疾患である」と形容詞で主張しない。
- 先行研究の空白を具体的に書く（何が測られていないか、どの集団で不明か）。
- 「本研究の目的は〜を明らかにすることである」「The aim of this study was to...」で終えてよい。
- 「本研究は重要である」と書かない。

方法 / Methods
- 受動態でよい。誰が何をどう測ったかが再現できる粒度で書く。
- 統計手法は、モデル、共変量、欠測の扱い、感度分析の順に。ソフトウェアとバージョンを書く。

結果 / Results
- 数値、信頼区間、p値を書いたら止める。解釈は考察に回す。
- 「興味深いことに」「注目すべきことに」「interestingly」「notably」を使わない。
- 表と重複する数値を本文で繰り返さない。本文には主要アウトカムと、表にない対比だけ。

考察 / Discussion
- 主要所見の言い直しを「洞察」のように見せて始めない。1文で所見を再掲し、2文目から先行研究との比較に入る。
- 先行研究との差は、対象集団、曝露定義、追跡期間、解析法の違いで説明する。「〜と一致した」だけで終わらない。
- 限界は「本研究には限界がある。第一に〜。第二に〜」と並べて終える。救済文を付けない。
- 自研究の貢献を「重要」「意義深い」と形容しない。

結語 / Conclusion
- 1〜2文。主要な数値と臨床的含意。
- 「今後のさらなる検討が望まれる」「warrants further investigation」だけで終わらない。書くなら、何をどう検証すべきかを書く。

## 5. 提出前チェック

1. データの後ろに意義づけが付いていないか
2. 禁止語彙が残っていないか（和文2節、英文3節）
3. 出典のない帰属（「〜とされている」「experts」）が残っていないか
4. 全角ダッシュ・em dash が残っていないか
5. 緒言と結語がテンプレで始まって・終わっていないか
6. 限界の後に救済文が続いていないか
7. 結果に「興味深いことに」「notably」が入っていないか
8. 3つ組を無理に作っていないか

`scripts/check.py --paper` で1、2、4、7の一部を機械検査できる。3、5、6、8は読んで確認する。
