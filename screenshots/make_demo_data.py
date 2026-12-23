"""Writes the demo study content shown in the App Store screenshots.

Usage: make_demo_data.py <home>   (files go in <home>/Documents)
"""
import json, pathlib, sys, time, uuid

docs = pathlib.Path(sys.argv[1]) / "Documents"
docs.mkdir(parents=True, exist_ok=True)
# The app's JSON stores dates as seconds since 2001.
NOW = int(time.time()) - 978_307_200 - 7_200


def uid(name):
    return str(uuid.uuid5(uuid.NAMESPACE_DNS, "demo." + name)).upper()


def save(name, rows):
    (docs / name).write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")


FRENCH = (
    "Le samedi matin, je vais au marché avec ma grand-mère. "
    "Elle connaît tous les marchands et leur demande toujours des nouvelles de leur famille. "
    "Nous achetons du pain, des tomates et un petit fromage de chèvre. "
    "« Goûte avant de choisir », me dit-elle en souriant. "
    "Ensuite, nous buvons un café en terrasse et nous regardons les passants. "
    "Quand il pleut, nous rentrons plus tôt et nous préparons une soupe. "
    "Ma grand-mère raconte alors des histoires de son enfance à la campagne. "
    "Je ne comprends pas toujours tous les mots, mais je les note dans mon carnet. "
    "Le soir, je relis la liste et j'essaie de m'en souvenir. "
    "La semaine suivante, elle me pose des questions pour voir ce que j'ai retenu. "
    "Parfois, je confonds deux mots qui se ressemblent. "
    "Elle rit, puis elle répète la phrase plus lentement. "
    "J'écoute bien sa voix et je répète après elle. "
    "Au marché, je commence à parler avec les marchands. "
    "Hier, j'ai commandé des pommes sans faire une seule faute. "
    "Le marchand m'a félicité et il m'a offert une poire. "
    "Ma grand-mère était très fière de moi. "
    "Si je trouve la bonne réponse, elle me laisse choisir le dessert. "
    "C'est ma façon préférée d'apprendre une langue."
)
save("textSamples.json", [
    dict(id=uid("fr"), body=FRENCH, importedAt=NOW, language="french"),
    dict(id=uid("ja"), body="明日の朝、駅で友達に会います。一緒に京都へ行って、古いお寺を見ます。", importedAt=NOW - 90_000, language="japanese"),
    dict(id=uid("de"), body="Am Wochenende fahren wir mit dem Zug in die Berge.", importedAt=NOW - 260_000, language="german"),
    dict(id=uid("zh"), body="週末我跟家人去夜市吃小吃。", importedAt=NOW - 430_000, language="chineseTraditional"),
])
save("imageSamples.json", [
    dict(id=uid("menu"), originalFilename="Scanned Photo", localURL="file:///tmp/menu.jpg",
         recognizedText="Soupe à l'oignon\nTarte aux pommes", importedAt=NOW - 170_000, language="french"),
])
save("recordings.json", [
    dict(id=uid("rec"), originalFilename="Lesson.m4a", localURL="file:///tmp/lesson.m4a",
         importedAt=NOW - 40_000, source="filesImporter", language="chineseTraditional"),
])

WORDS = [
    ("加油", "chineseTraditional", "keep going, you can do it", "明天要考試，加油！", "You have an exam tomorrow. You can do it!"),
    ("se souvenir", "french", "to remember", "J'essaie de me souvenir de ce mot.", "I'm trying to remember this word."),
    ("懐かしい", "japanese", "nostalgic, dearly missed", "この歌はとても懐かしいです。", "This song brings back fond memories."),
    ("die Gemütlichkeit", "german", "coziness, warm atmosphere", "Ich mag die Gemütlichkeit in diesem Café.", "I like the cozy feeling in this café."),
    ("夜市", "chineseTraditional", "night market", "我們晚上去夜市吃小吃。", "We go to the night market in the evening for snacks."),
    ("le marchand", "french", "merchant, stallholder", "Le marchand vend du fromage.", "The stallholder sells cheese."),
    ("駅", "japanese", "train station", "駅で友達に会います。", "I'm meeting a friend at the station."),
    ("das Fernweh", "german", "longing to travel", "Im Winter habe ich oft Fernweh.", "In winter I often long to travel."),
]
save("vocabulary.json", [
    dict(id=uid(w), text=w, addedAt=NOW - i * 50_000, language=lang, pronunciation="",
         translation=tr, exampleSentence=ex, exampleTranslation=ext)
    for i, (w, lang, tr, ex, ext) in enumerate(WORDS)
])
save("glossary.json", [
    dict(id=uid("jiayou"), term="加油", definition="Literally \"add oil\". My teacher says it before every test.",
         language="chineseTraditional", addedAt=NOW, source="manual"),
])
(docs / "titles.json").write_text(json.dumps({
    uid("fr"): "Saturday at the market", uid("ja"): "Trip to Kyoto", uid("de"): "Weekend plans",
    uid("zh"): "Night market", uid("menu"): "Café menu", uid("rec"): "Mandarin lesson 4",
}, ensure_ascii=False), encoding="utf-8")
