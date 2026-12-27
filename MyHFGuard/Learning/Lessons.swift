import Foundation

/// One topic from the client's "Learning module and videos" list, the same as the Android app.
/// `id` is shared with the website and Android, so coins collected there count here too.
/// `file` is the video number in LearningMedia; nil means the client has not sent the video yet.
struct Lesson: Identifiable, Equatable {
    let id: String
    let file: String?
    let title: LocalText

    /// Malay has its own video. Chinese and Tamil watch the English video with a translated voice.
    func videoURL(_ language: AppLanguage) -> URL? {
        file.flatMap { Bundle.main.url(forResource: "edu_\(language == .malay ? "ms" : "en")_\($0)", withExtension: "mp4") }
    }

    func voiceURL(_ language: AppLanguage) -> URL? {
        guard language == .chinese || language == .tamil else { return nil }
        return file.flatMap { Bundle.main.url(forResource: "edu_\($0)_\(language.rawValue)", withExtension: "mp3") }
    }

    func captions(_ language: AppLanguage) -> [Caption] {
        guard let file, let url = Bundle.main.url(forResource: "edu_\(file)_\(language.rawValue)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Caption].self, from: data)) ?? []
    }
}

/// One caption line; the times are in milliseconds.
struct Caption: Decodable, Equatable {
    let start: Int
    let end: Int
    let text: String
}

struct LearningModule: Identifiable {
    let id: String
    let title: LocalText
    let summary: LocalText
    let lessons: [Lesson]

    static let all: [LearningModule] = [
        LearningModule(id: "A", title: LocalText("Start here", "Mulakan di sini", "从这里开始", "இங்கே தொடங்குங்கள்"),
                       summary: LocalText("Learn what heart failure is, which symptoms to watch and when to get help.", "Ketahui apa itu kegagalan jantung, simptom yang perlu diperhatikan dan bila perlu mendapatkan bantuan.", "了解什么是心力衰竭、需要留意的症状以及何时求助。", "இதய செயலிழப்பு என்றால் என்ன, கவனிக்க வேண்டிய அறிகுறிகள், எப்போது உதவி பெற வேண்டும் என்பதை அறியுங்கள்."), lessons: [
            Lesson(id: "hf-what-is-heart-failure", file: "01", title: LocalText("What is heart failure?", "Apakah kegagalan jantung?", "什么是心力衰竭？", "இதய செயலிழப்பு என்றால் என்ன?")),
            Lesson(id: "hf-symptoms-to-watch", file: "02", title: LocalText("Symptoms to watch", "Simptom yang perlu diperhatikan", "需要留意的症状", "கவனிக்க வேண்டிய அறிகுறிகள்")),
            Lesson(id: "hf-when-to-call-or-go-to-hospital", file: "04", title: LocalText("When to call or go to hospital", "Bila perlu menghubungi atau pergi ke hospital", "何时打电话求助或去医院", "எப்போது அழைக்க வேண்டும் அல்லது மருத்துவமனைக்குச் செல்ல வேண்டும்")),
            Lesson(id: "hf-check-ups-and-care-team", file: "05", title: LocalText("Check-ups and your care team", "Pemeriksaan susulan dan pasukan penjagaan anda", "复诊与您的医护团队", "பரிசோதனைகளும் உங்கள் பராமரிப்புக் குழுவும்")),
        ]),
        LearningModule(id: "B", title: LocalText("Daily self-care", "Penjagaan kendiri harian", "日常自我护理", "தினசரி சுய பராமரிப்பு"),
                       summary: LocalText("Weight, salt, fluids, exercise and sleep.", "Berat badan, garam, cecair, senaman dan tidur.", "体重、盐分、液体、运动和睡眠。", "எடை, உப்பு, திரவங்கள், உடற்பயிற்சி மற்றும் தூக்கம்."), lessons: [
            Lesson(id: "hf-daily-weight-and-numbers", file: "03", title: LocalText("Daily weight and your numbers", "Berat badan harian dan bacaan anda", "每日体重与您的数值", "தினசரி எடையும் உங்கள் அளவீடுகளும்")),
            Lesson(id: "hf-eating-well-and-hidden-salt", file: "06", title: LocalText("Eating well and hidden salt", "Makan dengan sihat dan garam tersembunyi", "健康饮食与隐藏的盐分", "நல்ல உணவும் மறைந்திருக்கும் உப்பும்")),
            Lesson(id: "hf-fluids-and-hot-weather", file: "07", title: LocalText("Fluids and hot weather", "Cecair dan cuaca panas", "液体摄入与炎热天气", "திரவங்களும் வெப்பமான வானிலையும்")),
            Lesson(id: "hf-exercise-and-cardiac-rehab", file: "13", title: LocalText("Exercise and cardiac rehabilitation", "Senaman dan pemulihan jantung", "运动与心脏康复", "உடற்பயிற்சியும் இதய மறுவாழ்வும்")),
            Lesson(id: "hf-sleep-and-breathing", file: nil, title: LocalText("Sleep and breathing at night", "Tidur dan pernafasan pada waktu malam", "夜间睡眠与呼吸", "இரவில் தூக்கமும் சுவாசமும்")),
        ]),
        LearningModule(id: "C", title: LocalText("My medicines", "Ubat-ubatan saya", "我的药物", "என் மருந்துகள்"),
                       summary: LocalText("How your heart failure medicines work and how to take them safely.", "Bagaimana ubat kegagalan jantung anda berfungsi dan cara mengambilnya dengan selamat.", "心力衰竭药物如何起作用，以及如何安全服用。", "உங்கள் இதய செயலிழப்பு மருந்துகள் எப்படி வேலை செய்கின்றன, அவற்றைப் பாதுகாப்பாக எப்படி எடுப்பது."), lessons: [
            Lesson(id: "hf-your-medicines", file: "08", title: LocalText("Your medicines", "Ubat-ubatan anda", "您的药物", "உங்கள் மருந்துகள்")),
            Lesson(id: "hf-water-pills", file: "09", title: LocalText("Water pills", "Pil air (diuretik)", "利尿剂（排水药）", "நீர் மாத்திரைகள் (டையூரிடிக்)")),
            Lesson(id: "hf-ace-arb-arni", file: "10", title: LocalText("ACE inhibitor, ARB and ARNI", "Perencat ACE, ARB dan ARNI", "ACE抑制剂、ARB和ARNI", "ACE தடுப்பான், ARB மற்றும் ARNI")),
            Lesson(id: "hf-beta-blockers-mras-sglt2", file: "11", title: LocalText("Beta-blockers, MRAs and SGLT2 inhibitors", "Penyekat beta, MRA dan perencat SGLT2", "β受体阻滞剂、MRA和SGLT2抑制剂", "பீட்டா பிளாக்கர்கள், MRA மற்றும் SGLT2 தடுப்பான்கள்")),
            Lesson(id: "hf-safe-medicines", file: "12", title: LocalText("Safe medicines", "Ubat yang selamat", "安全用药", "பாதுகாப்பான மருந்துகள்")),
        ]),
        LearningModule(id: "D", title: LocalText("Habits and other conditions", "Tabiat dan keadaan lain", "生活习惯与其他疾病", "பழக்கங்களும் பிற நோய்களும்"),
                       summary: LocalText("Smoking, alcohol, blood pressure, cholesterol, diabetes and kidneys.", "Merokok, alkohol, tekanan darah, kolesterol, diabetes dan buah pinggang.", "吸烟、饮酒、血压、胆固醇、糖尿病和肾脏。", "புகைபிடித்தல், மது, இரத்த அழுத்தம், கொழுப்பு, நீரிழிவு மற்றும் சிறுநீரகங்கள்."), lessons: [
            Lesson(id: "hf-smoking-alcohol-drugs", file: "14", title: LocalText("Smoking, alcohol and drugs", "Merokok, alkohol dan dadah", "吸烟、饮酒与毒品", "புகைபிடித்தல், மது மற்றும் போதைப்பொருள்")),
            Lesson(id: "hf-blood-pressure-and-cholesterol", file: "15", title: LocalText("Blood pressure and cholesterol", "Tekanan darah dan kolesterol", "血压与胆固醇", "இரத்த அழுத்தமும் கொழுப்பும்")),
            Lesson(id: "hf-diabetes-and-kidneys", file: "16", title: LocalText("Diabetes and kidneys", "Diabetes dan buah pinggang", "糖尿病与肾脏", "நீரிழிவும் சிறுநீரகங்களும்")),
        ]),
        LearningModule(id: "E", title: LocalText("Living well", "Hidup dengan baik", "健康生活", "நலமாக வாழ்தல்"),
                       summary: LocalText("Vaccines, travel, driving, mood and motivation.", "Vaksin, perjalanan, memandu, emosi dan motivasi.", "疫苗、旅行、驾驶、情绪与动力。", "தடுப்பூசிகள், பயணம், வாகனம் ஓட்டுதல், மனநிலை மற்றும் ஊக்கம்."), lessons: [
            Lesson(id: "hf-vaccines-travel-driving", file: nil, title: LocalText("Vaccines, travel and driving", "Vaksin, perjalanan dan memandu", "疫苗、旅行与驾驶", "தடுப்பூசிகள், பயணம் மற்றும் வாகனம் ஓட்டுதல்")),
            Lesson(id: "hf-mood-and-motivation", file: nil, title: LocalText("Mood, motivation and living well", "Emosi, motivasi dan hidup dengan baik", "情绪、动力与健康生活", "மனநிலை, ஊக்கம் மற்றும் நலமான வாழ்வு")),
        ]),
        LearningModule(id: "F", title: LocalText("For family and caregivers", "Untuk keluarga dan penjaga", "给家人和照顾者", "குடும்பத்தினர் மற்றும் பராமரிப்பாளர்களுக்கு"),
                       summary: LocalText("How family members can help with daily care.", "Bagaimana ahli keluarga boleh membantu dalam penjagaan harian.", "家人如何协助日常护理。", "தினசரி பராமரிப்பில் குடும்பத்தினர் எப்படி உதவலாம்."), lessons: [
            Lesson(id: "hf-family-and-caregivers", file: nil, title: LocalText("For family and caregivers", "Untuk keluarga dan penjaga", "给家人和照顾者", "குடும்பத்தினர் மற்றும் பராமரிப்பாளர்களுக்கு")),
        ]),
        LearningModule(id: "G", title: LocalText("Optional topics", "Topik pilihan", "可选主题", "விருப்பத் தலைப்புகள்"),
                       summary: LocalText("Implanted devices, intimacy, pregnancy and menopause.", "Peranti implan, keintiman, kehamilan dan menopaus.", "植入式装置、亲密关系、怀孕与更年期。", "பொருத்தப்பட்ட சாதனங்கள், நெருக்கம், கர்ப்பம் மற்றும் மாதவிடாய் நிறுத்தம்."), lessons: [
            Lesson(id: "hf-implanted-devices", file: nil, title: LocalText("Implanted devices", "Peranti implan", "植入式装置", "பொருத்தப்பட்ட சாதனங்கள்")),
            Lesson(id: "hf-intimacy-pregnancy-menopause", file: nil, title: LocalText("Intimacy, pregnancy and menopause", "Keintiman, kehamilan dan menopaus", "亲密关系、怀孕与更年期", "நெருக்கம், கர்ப்பம் மற்றும் மாதவிடாய் நிறுத்தம்")),
        ]),
    ]
}
