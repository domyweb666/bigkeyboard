import UIKit

/// 記憶體保險絲（2026-12-09 多米真機）：每叫出一次鍵盤，記憶體多 3 MB 左右、一直不退（127 → 158 MB），
/// 最後被系統收掉，換成沒有候選字的系統備用鍵盤；只留豆鍵時連地球鍵都沒有，切不回來。
/// 漲的原因還沒找到：叫出紀錄多記「同時活著幾個鍵盤控制器」，下次真機數字看得出是不是控制器沒放掉。
/// 先擋住症狀：鍵盤收起、背景寫檔都做完之後，用量過線就自己結束，下次叫出重開（多讀一次字典，約 30 毫秒）。
/// 系統在打字中途收掉會掉字、換鍵盤；自己在收起之後結束，使用者看不到
enum MemoryFuse {
    /// 過線就重開。真機剛開 21～34 MB，漲到 158 MB 還活著，確切上限不知道，留一半
    static let limitMB = 100
    /// 收起後等多久再看：連續換輸入框時會馬上又叫出來，等一下確認真的收著
    static let settle: TimeInterval = 2
    /// 叫出過的控制器（不留住它們）：數得到幾個還活著
    private static let controllers = NSHashTable<KeyboardViewController>.weakObjects()
    /// 最後叫出的那個：它的畫面還在視窗裡就是還在用，不能結束
    private weak static var latest: KeyboardViewController?

    /// 現在還活著幾個鍵盤控制器。正常是 1（剛收起的舊的可能還在，2 也算正常）；一直變多就是收起後沒放掉
    static var alive: Int {
        controllers.allObjects.count
    }

    static func appearing(_ controller: KeyboardViewController) {
        controllers.add(controller)
        latest = controller
    }

    /// 鍵盤收起之後：等一下，還收著而且過線，就等背景寫檔做完再結束
    static func checkAfterHidden(writes queues: [DispatchQueue]) {
        DispatchQueue.main.asyncAfter(deadline: .now() + settle) {
            guard latest?.viewIfLoaded?.window == nil else { return }
            let used = OpenTiming.memory().now
            guard used >= limitMB else { return }
            // 寫檔都排在這些佇列上，而且都是主執行緒排進去的：這裡等完，之後不會再有新的
            for queue in queues {
                queue.sync {}
            }
            OpenTiming.noteFuse(memoryMB: used)
            exit(0)
        }
    }
}

extension KeyboardViewController {
    /// 收起後看記憶體（viewDidDisappear 叫）
    func checkMemoryAfterHidden() {
        MemoryFuse.checkAfterHidden(writes: [Self.dictionaryQueue, SystemClipboard.queue])
    }
}
