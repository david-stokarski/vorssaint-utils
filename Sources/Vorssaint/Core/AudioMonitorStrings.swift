// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Localized strings for the device channel list and input monitoring.
struct AudioMonitorStrings {
    let title: String
    let device: String
    let noDevices: String
    let channelCountFormat: String
    let inputs: String
    let outputs: String
    let monitor: String
    let caption: String
    let sendTo: String
    let off: String
    let stopSending: String
    let outputFormat: String
    let level: String
    let noOutputs: String
    let noInputs: String
    let unsupportedFormat: String
    let microphoneDenied: String
    let openSettings: String
    let islandHint: String
    let errorFormat: String
}

extension FeatureStrings {
    static func audioMonitor(_ language: AppLanguage) -> AudioMonitorStrings {
        switch language {
        case .enUS: return .enUS
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .sk: return .sk
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }
}

extension AudioMonitorStrings {
    static let enUS = AudioMonitorStrings(
        title: "Channels & monitoring",
        device: "Device",
        noDevices: "No audio devices found",
        channelCountFormat: "%d in · %d out",
        inputs: "Inputs",
        outputs: "Outputs",
        monitor: "Monitor inputs",
        caption: "Sends the inputs you choose straight to this device’s outputs. Use headphones to avoid feedback.",
        sendTo: "Send to",
        off: "Off",
        stopSending: "Don’t send",
        outputFormat: "Output %@",
        level: "Monitor level",
        noOutputs: "This device has no outputs, so its inputs can’t be monitored here.",
        noInputs: "This device has no inputs to monitor.",
        unsupportedFormat: "This device’s audio format can’t be monitored.",
        microphoneDenied: "Microphone access for Vorssaint is turned off in System Settings.",
        openSettings: "Open Settings",
        islandHint: "Choose which inputs to send in the Volume mixer panel.",
        errorFormat: "Couldn’t start monitoring (%@)"
    )

    static let ptBR = AudioMonitorStrings(
        title: "Canais e retorno",
        device: "Dispositivo",
        noDevices: "Nenhum dispositivo de áudio encontrado",
        channelCountFormat: "%d entradas · %d saídas",
        inputs: "Entradas",
        outputs: "Saídas",
        monitor: "Ouvir entradas",
        caption: "Envia as entradas escolhidas direto para as saídas deste dispositivo. Use fones de ouvido para evitar microfonia.",
        sendTo: "Enviar para",
        off: "Desligado",
        stopSending: "Não enviar",
        outputFormat: "Saída %@",
        level: "Nível do retorno",
        noOutputs: "Este dispositivo não tem saídas, então as entradas dele não podem ser ouvidas aqui.",
        noInputs: "Este dispositivo não tem entradas para ouvir.",
        unsupportedFormat: "O formato de áudio deste dispositivo não pode ser monitorado.",
        microphoneDenied: "O acesso ao microfone para o Vorssaint está desativado nos Ajustes do Sistema.",
        openSettings: "Abrir Ajustes",
        islandHint: "Escolha quais entradas enviar no painel do Mixer de volume.",
        errorFormat: "Não foi possível iniciar o retorno (%@)"
    )

    static let tr = AudioMonitorStrings(
        title: "Kanallar ve izleme",
        device: "Aygıt",
        noDevices: "Ses aygıtı bulunamadı",
        channelCountFormat: "%d giriş · %d çıkış",
        inputs: "Girişler",
        outputs: "Çıkışlar",
        monitor: "Girişleri izle",
        caption: "Seçtiğiniz girişleri doğrudan bu aygıtın çıkışlarına gönderir. Geri beslemeyi önlemek için kulaklık kullanın.",
        sendTo: "Gönder",
        off: "Kapalı",
        stopSending: "Gönderme",
        outputFormat: "Çıkış %@",
        level: "İzleme seviyesi",
        noOutputs: "Bu aygıtın çıkışı yok, bu yüzden girişleri burada izlenemez.",
        noInputs: "Bu aygıtın izlenecek girişi yok.",
        unsupportedFormat: "Bu aygıtın ses biçimi izlenemiyor.",
        microphoneDenied: "Vorssaint için mikrofon erişimi Sistem Ayarları’nda kapalı.",
        openSettings: "Ayarları Aç",
        islandHint: "Hangi girişlerin gönderileceğini Ses mikseri panelinden seçin.",
        errorFormat: "İzleme başlatılamadı (%@)"
    )

    static let ru = AudioMonitorStrings(
        title: "Каналы и мониторинг",
        device: "Устройство",
        noDevices: "Аудиоустройства не найдены",
        channelCountFormat: "Входов: %d · выходов: %d",
        inputs: "Входы",
        outputs: "Выходы",
        monitor: "Мониторинг входов",
        caption: "Передаёт выбранные входы прямо на выходы этого устройства. Используйте наушники, чтобы избежать обратной связи.",
        sendTo: "Отправить на",
        off: "Выкл.",
        stopSending: "Не отправлять",
        outputFormat: "Выход %@",
        level: "Уровень мониторинга",
        noOutputs: "У этого устройства нет выходов, поэтому его входы нельзя прослушать здесь.",
        noInputs: "У этого устройства нет входов для мониторинга.",
        unsupportedFormat: "Аудиоформат этого устройства не поддерживает мониторинг.",
        microphoneDenied: "Доступ Vorssaint к микрофону отключён в Системных настройках.",
        openSettings: "Открыть настройки",
        islandHint: "Выберите, какие входы отправлять, на панели микшера громкости.",
        errorFormat: "Не удалось начать мониторинг (%@)"
    )

    static let es = AudioMonitorStrings(
        title: "Canales y monitorización",
        device: "Dispositivo",
        noDevices: "No se encontraron dispositivos de audio",
        channelCountFormat: "%d entradas · %d salidas",
        inputs: "Entradas",
        outputs: "Salidas",
        monitor: "Monitorizar entradas",
        caption: "Envía las entradas que elijas directamente a las salidas de este dispositivo. Usa auriculares para evitar acoples.",
        sendTo: "Enviar a",
        off: "Desactivado",
        stopSending: "No enviar",
        outputFormat: "Salida %@",
        level: "Nivel de monitorización",
        noOutputs: "Este dispositivo no tiene salidas, así que sus entradas no se pueden monitorizar aquí.",
        noInputs: "Este dispositivo no tiene entradas que monitorizar.",
        unsupportedFormat: "El formato de audio de este dispositivo no se puede monitorizar.",
        microphoneDenied: "El acceso al micrófono para Vorssaint está desactivado en Ajustes del Sistema.",
        openSettings: "Abrir Ajustes",
        islandHint: "Elige qué entradas enviar en el panel del mezclador de volumen.",
        errorFormat: "No se pudo iniciar la monitorización (%@)"
    )

    static let sk = AudioMonitorStrings(
        title: "Kanály a odposluch",
        device: "Zariadenie",
        noDevices: "Nenašli sa žiadne zvukové zariadenia",
        channelCountFormat: "Vstupy: %d · výstupy: %d",
        inputs: "Vstupy",
        outputs: "Výstupy",
        monitor: "Odposluch vstupov",
        caption: "Posiela zvolené vstupy priamo na výstupy tohto zariadenia. Aby ste predišli spätnej väzbe, použite slúchadlá.",
        sendTo: "Poslať do",
        off: "Vypnuté",
        stopSending: "Neposielať",
        outputFormat: "Výstup %@",
        level: "Úroveň odposluchu",
        noOutputs: "Toto zariadenie nemá výstupy, preto sa jeho vstupy nedajú odpočúvať tu.",
        noInputs: "Toto zariadenie nemá žiadne vstupy na odposluch.",
        unsupportedFormat: "Zvukový formát tohto zariadenia sa nedá odpočúvať.",
        microphoneDenied: "Prístup k mikrofónu pre Vorssaint je vypnutý v Systémových nastaveniach.",
        openSettings: "Otvoriť nastavenia",
        islandHint: "Ktoré vstupy sa majú posielať, vyberiete v paneli mixéra hlasitosti.",
        errorFormat: "Odposluch sa nepodarilo spustiť (%@)"
    )

    static let de = AudioMonitorStrings(
        title: "Kanäle & Mithören",
        device: "Gerät",
        noDevices: "Keine Audiogeräte gefunden",
        channelCountFormat: "%d Ein · %d Aus",
        inputs: "Eingänge",
        outputs: "Ausgänge",
        monitor: "Eingänge mithören",
        caption: "Leitet die gewählten Eingänge direkt auf die Ausgänge dieses Geräts. Nutze Kopfhörer, um Rückkopplungen zu vermeiden.",
        sendTo: "Senden an",
        off: "Aus",
        stopSending: "Nicht senden",
        outputFormat: "Ausgang %@",
        level: "Mithörpegel",
        noOutputs: "Dieses Gerät hat keine Ausgänge, daher können seine Eingänge hier nicht mitgehört werden.",
        noInputs: "Dieses Gerät hat keine Eingänge zum Mithören.",
        unsupportedFormat: "Das Audioformat dieses Geräts kann nicht mitgehört werden.",
        microphoneDenied: "Der Mikrofonzugriff für Vorssaint ist in den Systemeinstellungen deaktiviert.",
        openSettings: "Einstellungen öffnen",
        islandHint: "Wähle im Lautstärkemixer-Bereich, welche Eingänge gesendet werden.",
        errorFormat: "Mithören konnte nicht gestartet werden (%@)"
    )

    static let fr = AudioMonitorStrings(
        title: "Canaux et retour",
        device: "Appareil",
        noDevices: "Aucun appareil audio trouvé",
        channelCountFormat: "%d entrées · %d sorties",
        inputs: "Entrées",
        outputs: "Sorties",
        monitor: "Écouter les entrées",
        caption: "Envoie les entrées choisies directement vers les sorties de cet appareil. Utilisez un casque pour éviter le larsen.",
        sendTo: "Envoyer vers",
        off: "Désactivé",
        stopSending: "Ne pas envoyer",
        outputFormat: "Sortie %@",
        level: "Niveau du retour",
        noOutputs: "Cet appareil n’a pas de sortie, ses entrées ne peuvent donc pas être écoutées ici.",
        noInputs: "Cet appareil n’a aucune entrée à écouter.",
        unsupportedFormat: "Le format audio de cet appareil ne permet pas l’écoute.",
        microphoneDenied: "L’accès au micro pour Vorssaint est désactivé dans Réglages Système.",
        openSettings: "Ouvrir les Réglages",
        islandHint: "Choisissez les entrées à envoyer dans le panneau du mixeur de volume.",
        errorFormat: "Impossible de lancer le retour (%@)"
    )

    static let it = AudioMonitorStrings(
        title: "Canali e monitoraggio",
        device: "Dispositivo",
        noDevices: "Nessun dispositivo audio trovato",
        channelCountFormat: "%d ingressi · %d uscite",
        inputs: "Ingressi",
        outputs: "Uscite",
        monitor: "Monitora ingressi",
        caption: "Invia gli ingressi scelti direttamente alle uscite di questo dispositivo. Usa le cuffie per evitare il larsen.",
        sendTo: "Invia a",
        off: "Disattivato",
        stopSending: "Non inviare",
        outputFormat: "Uscita %@",
        level: "Livello di monitoraggio",
        noOutputs: "Questo dispositivo non ha uscite, quindi i suoi ingressi non possono essere monitorati qui.",
        noInputs: "Questo dispositivo non ha ingressi da monitorare.",
        unsupportedFormat: "Il formato audio di questo dispositivo non può essere monitorato.",
        microphoneDenied: "L’accesso al microfono per Vorssaint è disattivato in Impostazioni di Sistema.",
        openSettings: "Apri Impostazioni",
        islandHint: "Scegli quali ingressi inviare nel pannello del mixer del volume.",
        errorFormat: "Impossibile avviare il monitoraggio (%@)"
    )

    static let ja = AudioMonitorStrings(
        title: "チャンネルとモニタリング",
        device: "デバイス",
        noDevices: "オーディオデバイスが見つかりません",
        channelCountFormat: "入力 %d · 出力 %d",
        inputs: "入力",
        outputs: "出力",
        monitor: "入力をモニタリング",
        caption: "選んだ入力をこのデバイスの出力へ直接送ります。ハウリングを防ぐにはヘッドフォンを使ってください。",
        sendTo: "送信先",
        off: "オフ",
        stopSending: "送信しない",
        outputFormat: "出力 %@",
        level: "モニターレベル",
        noOutputs: "このデバイスには出力がないため、ここでは入力をモニタリングできません。",
        noInputs: "このデバイスにはモニタリングできる入力がありません。",
        unsupportedFormat: "このデバイスのオーディオフォーマットはモニタリングできません。",
        microphoneDenied: "システム設定で Vorssaint のマイクへのアクセスがオフになっています。",
        openSettings: "設定を開く",
        islandHint: "送信する入力は、音量ミキサーのパネルで選べます。",
        errorFormat: "モニタリングを開始できませんでした（%@）"
    )

    static let ko = AudioMonitorStrings(
        title: "채널 및 모니터링",
        device: "기기",
        noDevices: "오디오 기기를 찾을 수 없음",
        channelCountFormat: "입력 %d · 출력 %d",
        inputs: "입력",
        outputs: "출력",
        monitor: "입력 모니터링",
        caption: "선택한 입력을 이 기기의 출력으로 바로 보냅니다. 하울링을 막으려면 헤드폰을 사용하세요.",
        sendTo: "보낼 곳",
        off: "끔",
        stopSending: "보내지 않음",
        outputFormat: "출력 %@",
        level: "모니터 레벨",
        noOutputs: "이 기기에는 출력이 없어 여기서 입력을 모니터링할 수 없습니다.",
        noInputs: "이 기기에는 모니터링할 입력이 없습니다.",
        unsupportedFormat: "이 기기의 오디오 형식은 모니터링할 수 없습니다.",
        microphoneDenied: "시스템 설정에서 Vorssaint의 마이크 접근이 꺼져 있습니다.",
        openSettings: "설정 열기",
        islandHint: "보낼 입력은 볼륨 믹서 패널에서 선택하세요.",
        errorFormat: "모니터링을 시작할 수 없음(%@)"
    )

    static let zhHans = AudioMonitorStrings(
        title: "通道与监听",
        device: "设备",
        noDevices: "未找到音频设备",
        channelCountFormat: "%d 输入 · %d 输出",
        inputs: "输入",
        outputs: "输出",
        monitor: "监听输入",
        caption: "将所选输入直接送到此设备的输出。请使用耳机以避免啸叫。",
        sendTo: "发送到",
        off: "关闭",
        stopSending: "不发送",
        outputFormat: "输出 %@",
        level: "监听音量",
        noOutputs: "此设备没有输出，因此无法在这里监听其输入。",
        noInputs: "此设备没有可监听的输入。",
        unsupportedFormat: "无法监听此设备的音频格式。",
        microphoneDenied: "“系统设置”中已关闭 Vorssaint 的麦克风访问权限。",
        openSettings: "打开设置",
        islandHint: "在音量混合器面板中选择要发送的输入。",
        errorFormat: "无法开始监听（%@）"
    )

    static let zhTW = AudioMonitorStrings(
        title: "聲道與監聽",
        device: "裝置",
        noDevices: "找不到音訊裝置",
        channelCountFormat: "%d 輸入 · %d 輸出",
        inputs: "輸入",
        outputs: "輸出",
        monitor: "監聽輸入",
        caption: "將所選輸入直接送到此裝置的輸出。請使用耳機以避免回授。",
        sendTo: "傳送到",
        off: "關閉",
        stopSending: "不傳送",
        outputFormat: "輸出 %@",
        level: "監聽音量",
        noOutputs: "此裝置沒有輸出，因此無法在這裡監聽其輸入。",
        noInputs: "此裝置沒有可監聽的輸入。",
        unsupportedFormat: "無法監聽此裝置的音訊格式。",
        microphoneDenied: "「系統設定」中已關閉 Vorssaint 的麥克風取用權限。",
        openSettings: "打開設定",
        islandHint: "在音量混音器面板中選擇要傳送的輸入。",
        errorFormat: "無法開始監聽（%@）"
    )

    static let zhHK = AudioMonitorStrings(
        title: "聲道與監聽",
        device: "裝置",
        noDevices: "找不到音訊裝置",
        channelCountFormat: "%d 輸入 · %d 輸出",
        inputs: "輸入",
        outputs: "輸出",
        monitor: "監聽輸入",
        caption: "將所選輸入直接送到此裝置的輸出。請使用耳機以避免回輸。",
        sendTo: "傳送到",
        off: "關閉",
        stopSending: "不傳送",
        outputFormat: "輸出 %@",
        level: "監聽音量",
        noOutputs: "此裝置沒有輸出，因此無法在這裏監聽其輸入。",
        noInputs: "此裝置沒有可監聽的輸入。",
        unsupportedFormat: "無法監聽此裝置的音訊格式。",
        microphoneDenied: "「系統設定」中已關閉 Vorssaint 的麥克風取用權限。",
        openSettings: "打開設定",
        islandHint: "在音量混音器面板中選擇要傳送的輸入。",
        errorFormat: "無法開始監聽（%@）"
    )

    static let uk = AudioMonitorStrings(
        title: "Канали й моніторинг",
        device: "Пристрій",
        noDevices: "Аудіопристроїв не знайдено",
        channelCountFormat: "Входів: %d · виходів: %d",
        inputs: "Входи",
        outputs: "Виходи",
        monitor: "Моніторинг входів",
        caption: "Передає вибрані входи прямо на виходи цього пристрою. Використовуйте навушники, щоб уникнути зворотного звʼязку.",
        sendTo: "Надіслати на",
        off: "Вимк.",
        stopSending: "Не надсилати",
        outputFormat: "Вихід %@",
        level: "Рівень моніторингу",
        noOutputs: "Цей пристрій не має виходів, тому його входи не можна прослухати тут.",
        noInputs: "Цей пристрій не має входів для моніторингу.",
        unsupportedFormat: "Аудіоформат цього пристрою не підтримує моніторинг.",
        microphoneDenied: "Доступ Vorssaint до мікрофона вимкнено в Системних параметрах.",
        openSettings: "Відкрити параметри",
        islandHint: "Виберіть, які входи надсилати, на панелі мікшера гучності.",
        errorFormat: "Не вдалося почати моніторинг (%@)"
    )
}
