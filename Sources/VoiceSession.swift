import Foundation

/// Only a complete utterance changes microphone state. In particular the
/// partial result "打开" can still become an ordinary "打开微信" command.
enum VoiceRequest: Equatable {
    case command, continuous, teach(URL)

    enum Turn: Equatable {
        case wait, startContinuous, finish
        case reply(String)
        case perform(AppUtterance)
        case teachName(String)
    }

    var listeningLimit: Int? { self == .continuous ? nil : 10 }

    func turn(_ text: String, final: Bool) -> Turn {
        guard final else { return .wait }
        var phrase = AppUtterance.compact(text)
        guard !phrase.isEmpty else { return .wait }
        if let hello = ["你好", "嘿", "嗨", "喂"].first(where: { phrase.hasPrefix($0) && phrase.count > $0.count }) {
            phrase.removeFirst(hello.count)
        }
        let name = String(phrase.prefix(2))
        if VoiceSummon.isName(name) || name == "项目" {
            phrase.removeFirst(name.count)
            if phrase.isEmpty { return .reply("我在听。") }
        }

        switch phrase {
        case "结束", "结束吧", "结束对话", "结束语音", "结束连续语音", "结束聊天",
             "关麦", "现在关麦", "关闭麦克风", "关掉麦克风", "停止聆听", "停止监听":
            return .finish
        default: break
        }
        if case .teach = self { return .teachName(text) }
        switch phrase {
        case "打开", "打开连续语音", "开启连续语音", "打开麦克风", "开始对话", "开启连续对话":
            return .startContinuous
        default: break
        }

        let action = AppUtterance.parse(text, alreadyAwake: true)
        guard self == .continuous, action == .unrelated else { return .perform(action) }
        switch phrase {
        case "你好", "嗨", "哈喽", "在吗", "你在吗", "听得到吗", "能听见吗":
            return .reply("我在呢，慢慢说。")
        case "谢谢", "谢谢你", "谢谢夏目", "辛苦了":
            return .reply("不客气，我还在听。")
        case "我累了", "好累", "有点累", "我好累":
            return .reply("歇一会儿吧，我陪着你。")
        case "几点了", "现在几点", "现在几点了":
            let time = Calendar.current.dateComponents([.hour, .minute], from: Date())
            return .reply(String(format: "现在是 %02d:%02d。", time.hour ?? 0, time.minute ?? 0))
        case "你能做什么", "你会什么", "帮助":
            return .reply("能打开软件、找文件、换角落。说「结束」关麦。")
        default:
            return .reply("没听懂这句。我还在听。")
        }
    }
}
