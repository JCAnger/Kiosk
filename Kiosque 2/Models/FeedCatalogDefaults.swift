import Foundation

/// Flux préinstallés, par adresse. Pour changer la sélection, ajoutez ou retirez une adresse ici :
/// elle doit exister dans le catalogue (`SuggestedFeed.all`), ce que vérifient les tests.
extension SuggestedFeed {

    /// À incrémenter à chaque changement de `defaultURLs` : au lancement suivant, l'app ajoute
    /// les flux préinstallés manquants, dans les deux langues.
    static let defaultsVersion = 5

    /// - Parameter storedVersion: dernière version appliquée (0 si aucune n'a jamais été appliquée).
    static func needsDefaultsCompletion(storedVersion: Int) -> Bool {
        storedVersion < defaultsVersion
    }

    static let defaultURLs: Set<String> = [

        // fr · france
        "https://www.francetvinfo.fr/titres.rss",   // franceinfo
        "https://www.lemonde.fr/rss/une.xml",   // Le Monde – À la une
        "https://www.lefigaro.fr/rss/figaro_actualites-a-la-une.xml",   // Le Figaro – À la une
        "https://www.liberation.fr/arc/outboundfeeds/rss-all/collection/accueil-une/?outputType=xml",   // Libération – À la une
        "https://www.20minutes.fr/feeds/rss-une.xml",   // 20 Minutes
        "https://www.ouest-france.fr/rss/une",   // Ouest-France
        "https://feeds.leparisien.fr/leparisien/rss",   // Le Parisien
        "https://www.lexpress.fr/arc/outboundfeeds/rss/alaune.xml",   // L’Express
        "https://www.huffingtonpost.fr/feeds/index.xml",   // Le HuffPost
        "https://www.la-croix.com/RSS",   // La Croix
        "https://www.radiofrance.fr/franceinter/rss",   // France Inter
        "https://www.nicematin.com/rss",   // Nice-Matin
        "https://www.ladepeche.fr/rss.xml",   // La Dépêche
        "https://www.midilibre.fr/rss.xml",   // Midi Libre
        "https://www.valeursactuelles.com/feed",   // Valeurs actuelles
        "https://www.lejdd.fr/rss.xml",   // Le JDD
        "https://www.francesoir.fr/rss.xml",   // FranceSoir
        "https://www.lefigaro.fr/rss/figaro_flash-actu.xml",   // Le Figaro – Flash actu
        "https://www.ledauphine.com/rss",   // Le Dauphiné libéré
        "https://www.republicain-lorrain.fr/rss",   // Le Républicain lorrain
        "https://www.nouvelobs.com/a-la-une/rss.xml",   // L’Obs
        "https://www.atlantico.fr/rss.xml",   // Atlantico
        "https://charliehebdo.fr/feed/",   // Charlie Hebdo
        "https://www.lalsace.fr/rss",   // L’Alsace
        "https://api.arretsurimages.net/api/public/rss/all-content",   // Arrêt sur images

        // fr · monde
        "https://www.france24.com/fr/rss",   // France 24
        "https://www.rfi.fr/fr/rss",   // RFI
        "https://www.courrierinternational.com/feed/all/rss.xml",   // Courrier international
        "https://www.lemonde.fr/international/rss_full.xml",   // Le Monde – International
        "https://fr.euronews.com/rss",   // Euronews
        "https://www.ledevoir.com/rss/manchettes.xml",   // Le Devoir (Québec)
        "https://legrandcontinent.eu/fr/feed/",   // Le Grand Continent
        "https://www.france24.com/fr/europe/rss",   // France 24 – Europe
        "https://www.francetvinfo.fr/monde/proche-orient.rss",   // franceinfo – Proche-Orient
        "https://www.francetvinfo.fr/monde.rss",   // franceinfo – Monde
        "https://www.20minutes.fr/feeds/rss-monde.xml",   // 20 Minutes – Monde
        "https://www.lefigaro.fr/rss/figaro_international.xml",   // Le Figaro – International
        "https://www.bfmtv.com/rss/international/",   // BFMTV – International
        "https://www.liberation.fr/arc/outboundfeeds/rss-all/category/international/?outputType=xml",   // Libération – International

        // fr · politique
        "https://www.lemonde.fr/politique/rss_full.xml",   // Le Monde – Politique
        "https://www.lefigaro.fr/rss/figaro_politique.xml",   // Le Figaro – Politique
        "https://www.francetvinfo.fr/politique.rss",   // franceinfo – Politique
        "https://www.mediapart.fr/articles/feed",   // Mediapart
        "https://www.lexpress.fr/arc/outboundfeeds/rss/politique.xml",   // L’Express – Politique
        "https://www.liberation.fr/arc/outboundfeeds/rss-all/category/politique/?outputType=xml",   // Libération – Politique
        "https://www.20minutes.fr/feeds/rss-politique.xml",   // 20 Minutes – Politique
        "https://regards.fr/feed/",   // Regards
        "https://www.bfmtv.com/rss/politique/",   // BFMTV – Politique
        "https://www.causeur.fr/feed",   // Causeur
        "https://www.lopinion.fr/index.rss",   // L’Opinion
        "https://www.lecanardenchaine.fr/rss/index.xml",   // Le Canard enchaîné
        "https://www.contexte.com/articles/rss",   // Contexte

        // fr · economie
        "https://www.lesechos.fr/rss/rss_une.xml",   // Les Echos – Une
        "https://www.lemonde.fr/economie/rss_full.xml",   // Le Monde – Économie
        "https://www.challenges.fr/rss.xml",   // Challenges
        "https://www.alternatives-economiques.fr/rss.xml",   // Alternatives économiques
        "https://www.bfmtv.com/rss/economie/",   // BFM Business
        "https://www.lefigaro.fr/rss/figaro_economie.xml",   // Le Figaro – Économie
        "https://www.20minutes.fr/feeds/rss-economie.xml",   // 20 Minutes – Économie
        "https://www.bfmtv.com/rss/crypto/",   // BFM Crypto
        "https://www.francetvinfo.fr/economie/emploi.rss",   // franceinfo – Emploi
        "https://www.maddyness.com/feed/",   // Maddyness
        "https://www.economiematin.fr/rss",   // Economie Matin
        "https://www.liberation.fr/arc/outboundfeeds/rss-all/category/economie/?outputType=xml",   // Libération – Économie
        "https://www.latribune.fr/rss/rubriques/actualite.html",   // La Tribune
        "https://feed.prismamediadigital.com/v1/cap/rss?limit=20",   // Capital

        // fr · tech
        "https://www.numerama.com/feed/",   // Numerama
        "https://next.ink/feed/",   // Next
        "https://www.frandroid.com/feed",   // Frandroid
        "https://korben.info/feed",   // Korben
        "https://www.01net.com/feed/",   // 01net
        "https://www.clubic.com/feed/news.rss",   // Clubic
        "https://www.lesnumeriques.com/rss.xml",   // Les Numériques
        "https://www.journaldugeek.com/feed/",   // Journal du Geek
        "https://www.presse-citron.net/feed/",   // Presse-citron
        "https://www.phonandroid.com/feed",   // Phonandroid
        "https://www.zdnet.fr/feeds/rss/actualites/",   // ZDNet France
        "https://www.itespresso.fr/feed",   // ITespresso
        "https://www.silicon.fr/feed",   // Silicon.fr
        "https://www.numerama.com/tech/feed/",   // Numerama – Tech
        "https://linuxfr.org/news.atom",   // LinuxFr.org
        "https://www.begeek.fr/feed",   // Begeek
        "https://framablog.org/feed/",   // Framablog
        "https://www.tomshardware.fr/feed/",   // Tom’s Hardware France

        // fr · sciences
        "https://www.futura-sciences.com/rss/actualites.xml",   // Futura Sciences
        "https://theconversation.com/fr/articles.atom",   // The Conversation France
        "https://www.sciencesetavenir.fr/rss.xml",   // Sciences et Avenir
        "https://lejournal.cnrs.fr/rss",   // CNRS Le journal
        "https://www.lemonde.fr/sciences/rss_full.xml",   // Le Monde – Sciences
        "https://www.futura-sciences.com/rss/sante/actualites.xml",   // Futura – Santé
        "https://www.science-et-vie.com/feed",   // Science & Vie
        "https://www.doctissimo.fr/rss/",   // Doctissimo
        "https://www.inserm.fr/feed/",   // Inserm
        "https://www.cieletespace.fr/rss",   // Ciel & Espace

        // fr · culture
        "https://www.radiofrance.fr/franceculture/rss",   // France Culture
        "https://www.konbini.com/fr/feed/",   // Konbini
        "https://www.jeuxvideo.com/rss/rss.xml",   // jeuxvideo.com
        "https://usbeketrica.com/fr/rss",   // Usbek & Rica
        "https://www.telerama.fr/rss/une.xml",   // Télérama – Une
        "https://www.telerama.fr/rss/cinema.xml",   // Télérama – Cinéma
        "https://www.liberation.fr/arc/outboundfeeds/rss-all/category/culture/?outputType=xml",   // Libération – Culture
        "https://www.lexpress.fr/arc/outboundfeeds/rss/culture.xml",   // L’Express – Culture
        "https://www.ecranlarge.com/feed",   // Écran Large
        "https://www.livreshebdo.fr/rss.xml",   // Livres Hebdo
        "https://www.radiofrance.fr/francemusique/rss",   // France Musique
        "https://www.beauxarts.com/feed/",   // Beaux Arts

        // fr · people
        "https://www.public.fr/feed",   // Public
        "https://www.parismatch.com/rss/people.xml",   // Paris Match – People
        "https://www.closermag.fr/rss",   // Closer
        "https://www.20minutes.fr/feeds/rss-people.xml",   // 20 Minutes – People
        "https://www.telestar.fr/rss",   // Télé Star
        "https://www.programme-tv.net/rss/news.xml",   // Programme TV

        // fr · sport
        "https://dwh.lequipe.fr/api/edito/rss?path=/",   // L’Équipe
        "https://rmcsport.bfmtv.com/rss/fil-sport/",   // RMC Sport
        "https://dwh.lequipe.fr/api/edito/rss?path=/Football/",   // L’Équipe – Football
        "https://www.rugbyrama.fr/rss.xml",   // Rugbyrama
        "https://fr.motorsport.com/rss/all/news/",   // Motorsport.com France
        "https://www.basketusa.com/feed/",   // BasketUSA
        "https://fr.motorsport.com/rss/f1/news/",   // Motorsport.com – F1
        "https://feeds.leparisien.fr/leparisien/rss/sports",   // Le Parisien – Sports
        "https://www.ouest-france.fr/rss/sport",   // Ouest-France – Sport
        "https://www.basketsession.com/feed",   // BasketSession

        // fr · environnement
        "https://reporterre.net/spip.php?page=backend",   // Reporterre
        "https://vert.eco/feed",   // Vert
        "https://basta.media/spip.php?page=backend",   // Basta!
        "https://www.actu-environnement.com/flux/rss/environnement/",   // Actu-Environnement
        "https://www.wwf.fr/rss.xml",   // WWF France
        "https://www.greenpeace.fr/feed/",   // Greenpeace France
        "https://www.goodplanet.info/feed/",   // GoodPlanet
        "https://www.lesnumeriques.com/voiture/rss.xml",   // Les Numériques – Auto

        // en · monde
        "https://feeds.bbci.co.uk/news/world/rss.xml",   // BBC News – World
        "https://rss.nytimes.com/services/xml/rss/nyt/World.xml",   // The New York Times – World
        "https://www.aljazeera.com/xml/rss/all.xml",   // Al Jazeera
        "https://www.france24.com/en/rss",   // France 24 – English
        "https://rss.dw.com/rdf/rss-en-all",   // Deutsche Welle (English)
        "https://feeds.bbci.co.uk/news/rss.xml",   // BBC News – Top stories
        "https://rss.nytimes.com/services/xml/rss/nyt/HomePage.xml",   // The New York Times – Home
        "https://feeds.npr.org/1004/rss.xml",   // NPR – World
        "https://feeds.skynews.com/feeds/rss/home.xml",   // Sky News – Home
        "https://feeds.skynews.com/feeds/rss/world.xml",   // Sky News – World
        "https://www.euronews.com/rss",   // Euronews (English)
        "https://feeds.npr.org/1001/rss.xml",   // NPR – News
        "https://www.economist.com/leaders/rss.xml",   // The Economist – Leaders
        "https://timesofindia.indiatimes.com/rssfeedstopstories.cms",   // The Times of India
        "https://www.abc.net.au/news/feed/51120/rss.xml",   // ABC News (Australia)
        "https://www.japantimes.co.jp/feed/",   // The Japan Times
        "https://www.cbc.ca/webfeed/rss/rss-topstories",   // CBC News
        "https://www.politico.eu/feed/",   // Politico Europe
        "https://www.scmp.com/rss/91/feed",   // South China Morning Post
        "https://feeds.washingtonpost.com/rss/world",   // The Washington Post – World

        // en · politique
        "https://rss.nytimes.com/services/xml/rss/nyt/Politics.xml",   // NYT – Politics
        "https://rss.politico.com/politics-news.xml",   // Politico (US)
        "https://feeds.npr.org/1014/rss.xml",   // NPR – Politics
        "https://api.axios.com/feed/",   // Axios
        "https://thehill.com/feed/",   // The Hill
        "https://feeds.bbci.co.uk/news/politics/rss.xml",   // BBC – Politics
        "https://feeds.skynews.com/feeds/rss/politics.xml",   // Sky News – Politics
        "https://feeds.washingtonpost.com/rss/politics",   // The Washington Post – Politics

        // en · economie
        "https://rss.nytimes.com/services/xml/rss/nyt/Business.xml",   // The New York Times – Business
        "https://rss.nytimes.com/services/xml/rss/nyt/Economy.xml",   // The New York Times – Economy
        "https://feeds.bbci.co.uk/news/business/rss.xml",   // BBC – Business
        "https://feeds.npr.org/1006/rss.xml",   // NPR – Business
        "https://feeds.content.dowjones.io/public/rss/mw_topstories",   // MarketWatch
        "https://feeds.skynews.com/feeds/rss/business.xml",   // Sky News – Business
        "https://www.economist.com/finance-and-economics/rss.xml",   // The Economist – Finance
        "https://www.cnbc.com/id/100003114/device/rss/rss.html",   // CNBC – Top news
        "https://cointelegraph.com/rss",   // Cointelegraph
        "https://www.ft.com/rss/home",   // Financial Times – Home
        "https://feeds.businessinsider.com/custom/all",   // Business Insider
        "https://feeds.bloomberg.com/markets/news.rss",   // Bloomberg – Markets
        "https://feeds.washingtonpost.com/rss/business",   // The Washington Post – Business

        // en · tech
        "https://www.theverge.com/rss/index.xml",   // The Verge
        "https://feeds.arstechnica.com/arstechnica/index",   // Ars Technica
        "https://www.wired.com/feed/rss",   // Wired
        "https://www.apple.com/newsroom/rss-feed.rss",   // Apple Newsroom
        "https://feeds.macrumors.com/MacRumors-All",   // MacRumors
        "https://9to5mac.com/feed/",   // 9to5Mac
        "https://daringfireball.net/feeds/main",   // Daring Fireball
        "https://www.swift.org/atom.xml",   // Swift.org
        "https://www.swiftbysundell.com/feed.rss",   // Swift by Sundell
        "https://www.hackingwithswift.com/articles/rss",   // Hacking with Swift
        "https://www.engadget.com/rss.xml",   // Engadget
        "https://thenextweb.com/feed",   // The Next Web
        "https://mashable.com/feeds/rss/all",   // Mashable
        "https://www.cnet.com/rss/news/",   // CNET
        "https://www.techradar.com/rss",   // TechRadar
        "https://9to5google.com/feed/",   // 9to5Google
        "https://rss.slashdot.org/Slashdot/slashdotMain",   // Slashdot
        "https://www.androidauthority.com/feed/",   // Android Authority
        "https://www.theregister.com/headlines.atom",   // The Register
        "https://www.technologyreview.com/feed/",   // MIT Technology Review
        "https://deepmind.google/blog/rss.xml",   // Google DeepMind
        "https://gizmodo.com/rss",   // Gizmodo
        "https://openai.com/blog/rss.xml",   // OpenAI
        "https://news.ycombinator.com/rss",   // Hacker News
        "https://blog.google/rss/",   // Google – The Keyword
        "https://feeds.npr.org/1019/rss.xml",   // NPR – Technology

        // en · sciences
        "https://www.nature.com/nature.rss",   // Nature
        "https://www.quantamagazine.org/feed/",   // Quanta Magazine
        "https://www.nasa.gov/feed/",   // NASA – Actualités
        "https://www.science.org/rss/news_current.xml",   // Science (AAAS)
        "https://www.space.com/feeds/all",   // Space.com
        "https://www.livescience.com/feeds/all",   // Live Science
        "https://phys.org/rss-feed/",   // Phys.org

        // en · culture
        "https://pitchfork.com/feed/feed-news/rss",   // Pitchfork
        "https://www.rollingstone.com/feed/",   // Rolling Stone
        "https://www.hollywoodreporter.com/feed/",   // The Hollywood Reporter
        "https://variety.com/feed/",   // Variety
        "https://www.nme.com/feed",   // NME
        "https://www.indiewire.com/feed/",   // IndieWire
        "https://deadline.com/feed/",   // Deadline
        "https://www.slashfilm.com/feed/",   // /Film
        "https://www.stereogum.com/feed/",   // Stereogum
        "https://feeds.skynews.com/feeds/rss/entertainment.xml",   // Sky News – Entertainment

        // en · people
        "https://www.eonline.com/syndication/feeds/rssfeeds/topstories.xml",   // E! Online
        "https://www.tmz.com/rss.xml",   // TMZ
        "https://pagesix.com/feed/",   // Page Six
        "https://www.justjared.com/feed/",   // Just Jared
        "https://www.vanityfair.com/feed/rss",   // Vanity Fair
        "https://www.hellomagazine.com/rss/",   // HELLO!
        "https://www.dazeddigital.com/rss",   // Dazed
        "https://www.mirror.co.uk/3am/?service=rss",   // Mirror – Celebrity

        // en · sport
        "https://feeds.bbci.co.uk/sport/rss.xml",   // BBC Sport
        "https://www.espn.com/espn/rss/soccer/news",   // ESPN – Soccer
        "https://www.espn.com/espn/rss/news",   // ESPN – Top headlines
        "https://www.skysports.com/rss/12040",   // Sky Sports – Football
        "https://www.skysports.com/rss/12433",   // Sky Sports – F1
        "https://www.formula1.com/content/fom-website/en/latest/all.xml",   // Formula1.com
        "https://www.cyclingnews.com/feeds.xml",   // Cyclingnews
        "https://www.autosport.com/rss/feed/all",   // Autosport
        "https://www.racefans.net/feed/",   // RaceFans
        "https://feeds.washingtonpost.com/rss/sports",   // The Washington Post – Sports

        // en · environnement
        "https://insideclimatenews.org/feed/",   // Inside Climate News
        "https://grist.org/feed/",   // Grist
        "https://e360.yale.edu/feed.xml",   // Yale Environment 360
    ]
}
