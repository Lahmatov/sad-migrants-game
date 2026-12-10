import SwiftUI

/// Что нарисовать в сцене, пока нет настоящей картинки.
///
/// Рецепт собирается из двух частей: «где мы» (акт задаёт небо, свет,
/// погоду) и «что это за место» (имя сцены задаёт море, улицу, комнату).
struct SceneRecipe {
    enum Place {
        case sea(Shore)
        case city
        case interior
        case office
        case phone(PhoneKind)
        case plane
        case stadium
        case court
        case bricks
    }

    enum Shore { case pebbles, sand, rocks }
    /// Кто стоит на берегу. Со спины, без лиц — как в брифе к картинкам.
    enum Figures { case none, family, dadAlone }
    enum PhoneKind { case notification, chat, video }

    var place: Place = .interior
    var sky: [Color] = [E32.navy, E32.slate, E32.steel]
    var sea: [Color] = [E32.ocean, E32.sky]
    var buildings: [Color] = [E32.night, E32.navy]
    var street: Color = E32.slate
    var wall: Color = E32.slate
    var floor: Color = E32.navy
    var windowLight: Color = E32.gold
    var sun: Color?
    var snow = false
    var rain = false
    var stars = false
    var seagulls = false
    var mountains = false
    var palms = false
    var neon = false
    var steam = false
    var fairyLights = false
    var breath = false
    var suitcase = false
    /// Что видно в окне комнаты.
    var windowSea = false
    var figures: Figures = .none

    static func make(scene: String?, act: String) -> SceneRecipe {
        var r = mood(act: act)
        let name = scene ?? ""

        switch name {
        case "batumi_beach":
            r.place = .sea(.pebbles); r.mountains = true; r.figures = .family
        case "batumi_rain":
            r.place = .sea(.pebbles); r.rain = true; r.sky = [E32.slate, E32.steel, E32.mist]
        case "batumi_boulevard":
            r.place = .sea(.pebbles); r.palms = true; r.neon = true
        case "figueira_beach":
            r.place = .sea(.sand); r.seagulls = true; r.figures = .family
        case "figueira_lake":
            // Озеро в соснах: тихая тёмная вода вместо прибоя.
            r.place = .sea(.sand); r.sea = [E32.pine, E32.ocean]
        case "ocean":
            r.place = .sea(.rocks); r.sky = [E32.steel, E32.mist, E32.cloud]; r.sea = [E32.deepSea, E32.ocean]
            r.figures = .dadAlone
        case "memory":
            // Детство: снежный двор девяностых в тёплых, выцветших тонах.
            r = mood(act: "packing"); r.place = .city; r.snow = true
            r.sky = [E32.brown, E32.clay, E32.tan]
        case "cabo_da_roca":
            // Край Европы: обрыв и океан до горизонта, ветер.
            r.place = .sea(.rocks); r.sky = [E32.steel, E32.mist, E32.cloud]; r.sea = [E32.deepSea, E32.ocean]
            r.seagulls = true; r.figures = .dadAlone
        case "azores":
            // Зелёные кратеры над океаном, мелкий дождь.
            r.place = .sea(.rocks); r.mountains = true; r.sea = [E32.ocean, E32.sky]; r.rain = true
        case "malaga_beach":
            // Средиземное море: тёплое и спокойное, без португальских чаек.
            r = mood(act: "oeiras"); r.place = .sea(.sand); r.palms = true; r.figures = .family
        case "ocean_sunset", "oeiras_beach":
            r = mood(act: "oeiras"); r.place = .sea(.sand); r.seagulls = true; r.figures = .family
        case "yard_home", "exchange", "tbilisi_old_town", "batumi_street", "lisbon_street",
             "figueira_street", "oeiras_street", "batumi_kindergarten", "figueira_school",
             "oeiras_school", "playground", "paris":
            r.place = .city
            if name == "exchange" { r.neon = true; r.stars = true }
            if name == "batumi_street" { r.neon = true; r.rain = true }
            if name.hasSuffix("_school") || name == "batumi_kindergarten" { r.stars = false }
        case "plane":
            r.place = .plane
        case "car":
            // Дорога через перевал: горы и облака, без моря.
            r.place = .sea(.rocks); r.mountains = true; r.sea = [E32.pine, E32.green]
            r.sky = [E32.steel, E32.mist, E32.cloud]
        case "stadium":
            r.place = .stadium
        case "padel":
            r.place = .court
        case "legoland":
            r.place = .bricks
        case "phone":
            r.place = .phone(.notification)
        case "phone_chat":
            r.place = .phone(.chat)
        case "phone_video":
            r.place = .phone(.video)
        case "financas", "bank", "aima", "ctt_post", "clinic", "hospital", "lawyer",
             "public_service_hall", "border", "supermarket", "batumi_supermarket",
             "car_dealer", "airport_home", "airport_arrivals", "transit", "university", "office":
            r.place = .office
        default:
            r.place = .interior
            r.suitcase = name == "suitcase"
            r.steam = ["kitchen_mom", "batumi_cafe", "pastelaria"].contains(name)
            r.fairyLights = ["friends_kitchen", "batumi_bar", "figueira_flat_party"].contains(name)
            r.breath = name == "flat_cold"
            if name == "flat_cold" { r.wall = E32.steel; r.windowLight = E32.cloud }
            if name == "batumi_bar" { r.rain = true }
            if name == "lisbon_flat_keys" { r = mood(act: "oeiras"); r.windowSea = true }
        }
        return r
    }

    /// Свет и погода места. Петербург — сумерки и снег, Тбилиси — тёплый
    /// вечер, Батуми — серо-зелёное море, Португалия — солнце, Оэйраш — закат.
    static func mood(act: String) -> SceneRecipe {
        var r = SceneRecipe()
        switch act {
        case "tbilisi":
            r.sky = [E32.plum, E32.brown, E32.clay, E32.tan]
            r.buildings = [E32.plum, E32.brown]
            r.street = E32.brown
            r.wall = E32.clay; r.floor = E32.brown
            r.stars = true
        case "batumi":
            r.sky = [E32.slate, E32.steel, E32.mist]
            r.sea = [E32.deepSea, E32.pine]
            r.buildings = [E32.navy, E32.slate]
            r.street = E32.navy
            r.wall = E32.mist; r.floor = E32.steel
            r.windowSea = true
        case "figueira", "figueira2":
            r.sky = [E32.sky, E32.cyan, E32.cloud]
            r.sea = [E32.ocean, E32.sky]
            r.buildings = [E32.sand, E32.cloud]
            r.street = E32.tan
            r.wall = E32.sand; r.floor = E32.clay
            r.sun = E32.lemon
        case "oeiras":
            r.sky = [E32.purple, E32.magenta, E32.pink, E32.tangerine, E32.gold]
            r.sea = [E32.purple, E32.ocean]
            r.buildings = [E32.plum, E32.purple]
            r.street = E32.plum
            r.wall = E32.peach; r.floor = E32.brown
            r.sun = E32.lemon
        default:
            // Петербург: сборы и отъезд.
            r.sky = [E32.night, E32.navy, E32.slate, E32.steel]
            r.buildings = [E32.night, E32.navy]
            r.street = E32.slate
            r.wall = E32.slate; r.floor = E32.navy
            r.snow = true
        }
        return r
    }
}
