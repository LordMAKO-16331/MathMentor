import Foundation

struct PracticeItem {
    let structure: String
    let level: Int
    let problem: ConfirmedProblem
    var id: String { structure + ":" + problem.question }
    static let levels = ["基础","巩固","进阶"]

    // 每项依次为考点、题面、等价的中间步骤、完整答案。
    static func templates(_ skill: Skill, _ n: Int) -> [(String,String,String,String)] {
        switch skill {
        case .integers: return [
            ("异号相加", "-\(n)+2", "2-\(n)", "\(2-n)"),
            ("减去负数", "\(n)-(-4)", "\(n)+4", "\(n+4)"),
            ("乘加", "2-3×\(n)", "2-\(3*n)", "\(2-3*n)"),
            ("括号除法", "(\(2*n)+4)÷(-2)", "-\(n)-2", "\(-n-2)"),
            ("嵌套分配", "3-2(4-\(n))", "3-8+\(2*n)", "\(2*n-5)"),
        ]
        case .rational: return [
            ("异分母", "\(n)/3+1/6", "\(2*n)/6+1/6", "\(2*n+1)/6"),
            ("小数乘法", "-0.5×\(n)", "-\(n)/2", "-\(n)/2"),
            ("除以分数", "\(n)÷(-2/3)", "-\(n)×3/2", "-\(3*n)/2"),
            ("乘积符号", "\(n)+(-0.3×|-0.7|)", "\(n)-0.21", "\(100*n-21)/100"),
            ("复合分数", "(1/2+\(n))/(3/4)", "\(2*n+1)/2×4/3", "\(4*n+2)/3"),
        ]
        case .absolute: return [
            ("负数距离", "|-\(n)|", "0+\(n)", "\(n)"),
            ("差的绝对值", "|2-\(n)|", "\(n)-2", "\(n-2)"),
            ("双距离", "|-\(n)|-|2|", "\(n)-2", "\(n-2)"),
            ("负系数", "1-2|1-\(n)|", "1-2×\(n-1)", "\(3-2*n)"),
            ("根式比较", "|√2-\(n)|+1", "\(n)-√2+1", "\(n+1)-√2"),
        ]
        case .power: return [
            ("负底数", "(-\(n))²", "\(n)×\(n)", "\(n*n)"),
            ("符号优先级", "-\(n)²+1", "1-\(n*n)", "\(1-n*n)"),
            ("零次幂", "\(n)⁰+2³", "1+8", "9"),
            ("负指数", "\(n)⁻²", "1/(\(n)×\(n))", "1/\(n*n)"),
            ("分数底数", "(2/\(n))⁻²-1", "\(n*n)/4-1", "\(n*n-4)/4"),
        ]
        case .root: return [
            ("算术平方根", "√\(n*n)", "√(\(n)²)", "\(n)"),
            ("根号内平方", "√((-\(n))²)", "|-\(n)|", "\(n)"),
            ("提取平方因子", "√\(2*n*n)", "√(\(n*n)×2)", "\(n)√2"),
            ("合并根式", "√\(2*n*n)+√2", "\(n)√2+√2", "\(n+1)√2"),
            ("共轭乘法", "(\(n)+√3)(\(n)-√3)", "\(n*n)-3", "\(n*n-3)"),
        ]
        case .combine: return [
            ("一次项", "\(n)x-2x", "(\(n)-2)x", "\(n-2)x"),
            ("分离常数", "\(n)a+3-2a", "(\(n)-2)a+3", "\(n-2)a+3"),
            ("不同次数", "x²+\(n)x+2x²", "(1+2)x²+\(n)x", "3x²+\(n)x"),
            ("多变量", "\(n)ab-2a+ab", "(\(n)+1)ab-2a", "\(n+1)ab-2a"),
            ("分数系数", "\(n)x/2-x/3+1", "(\(3*n)-2)x/6+1", "\(3*n-2)x/6+1"),
        ]
        case .expand: return [
            ("单括号", "\(n)(x+2)", "\(n)x+\(n)×2", "\(n)x+\(2*n)"),
            ("减括号", "x-(\(n)x-1)", "x-\(n)x+1", "\(1-n)x+1"),
            ("双括号", "\(n)(x-1)+2(x+1)", "\(n)x-\(n)+2x+2", "\(n+2)x-\(n-2)"),
            ("嵌套括号", "2(x-\(n)(1-x))", "2(x-\(n)+\(n)x)", "\(2*n+2)x-\(2*n)"),
            ("多变量分配", "a(\(n)b-a)-2ab", "\(n)ab-a²-2ab", "\(n-2)ab-a²"),
        ]
        case .product: return [
            ("单项相乘", "\(n)a×2b", "\(n)×2ab", "\(2*n)ab"),
            ("平方差", "(x+\(n))(x-\(n))", "x²-\(n)²", "x²-\(n*n)"),
            ("完全平方", "(a-\(n))²", "a²-2×\(n)a+\(n)²", "a²-\(2*n)a+\(n*n)"),
            ("交叉相乘", "(x+2)(x+\(n))", "x²+2x+\(n)x+\(2*n)", "x²+\(n+2)x+\(2*n)"),
            ("多元平方差", "(\(n)a+b)(\(n)a-b)", "(\(n)a)²-b²", "\(n*n)a²-b²"),
        ]
        case .factor: return [
            ("提数字", "因式分解：\(n)a+\(2*n)b", "\(n)a+\(n)×2b", "\(n)(a+2b)"),
            ("提字母", "因式分解：x²+\(n)x", "x×x+\(n)x", "x(x+\(n))"),
            ("平方差", "因式分解：x²-\(n*n)", "x²-\(n)²", "(x+\(n))(x-\(n))"),
            ("完全平方", "因式分解：a²+\(2*n)a+\(n*n)", "a²+2×\(n)a+\(n)²", "(a+\(n))²"),
            ("先提再分", "因式分解：2x²-\(2*n*n)", "2(x²-\(n*n))", "2(x+\(n))(x-\(n))"),
        ]
        case .transpose: return [
            ("两侧未知项", "2x=x+\(n)", "2x-x=\(n)", "x=\(n)"),
            ("右侧负项", "x+2=\(2*n+2)-x", "2x=\(2*n)", "x=\(n)"),
            ("分数项", "x/2+\(n)=x", "x/2=\(n)", "x=\(2*n)"),
            ("去括号", "3(x-1)=x+\(2*n-3)", "2x=\(2*n)", "x=\(n)"),
            ("两侧括号", "3(x+\(n))=2(x-1)", "3x-2x=-2-\(3*n)", "x=\(-2-3*n)"),
        ]
        case .equation: return [
            ("加法逆运算", "x+\(n)=2", "x=2-\(n)", "x=\(2-n)"),
            ("未知减数", "\(2*n)-a=3", "-a=3-\(2*n)", "a=\(2*n-3)"),
            ("分数系数", "y/3+1=\(n)", "y/3=\(n-1)", "y=\(3*n-3)"),
            ("双侧移项", "3x+\(n)=x+\(3*n)", "2x=\(2*n)", "x=\(n)"),
            ("括号分母", "(m+2)/3=m-\(n)", "m+2=3m-\(3*n)", "m=\(3*n+2)/2"),
            ("消去后矛盾", "2(x+\(n))=2x+\(2*n+1)", "2x+\(2*n)=2x+\(2*n+1)", "无解"),
            ("消去后恒等", "3(x-\(n))=3x-\(3*n)", "3x-\(3*n)=3x-\(3*n)", "无穷多解"),
        ]
        case .system: return [
            ("加减消元", "x+y=\(n+1);x-y=\(n-1)", "2x=\(2*n)", "x=\(n),y=1"),
            ("直接代入", "x=2y;x+y=\(3*n)", "3y=\(3*n)", "x=\(2*n),y=\(n)"),
            ("倍乘消元", "2x+3y=\(2*n+3);3x+2y=\(3*n+2)", "5x=\(5*n)", "x=\(n),y=1"),
            ("平行矛盾", "x+y=\(n);2x+2y=\(2*n+1)", "x+y=\(n);x+y=\(2*n+1)/2", "无解"),
            ("两式重合", "x-y=\(n);3x-3y=\(3*n)", "x-y=\(n);x-y=\(n)", "无穷多解"),
        ]
        case .quadratic: return [
            ("直接开方", "x²=\(n*n)", "x²-\(n*n)=0", "x=±\(n)"),
            ("提公因式", "x²-\(n)x=0", "x(x-\(n))=0", "x=0,x=\(n)"),
            ("分解两根", "x²-\(n+1)x+\(n)=0", "(x-1)(x-\(n))=0", "x=1,x=\(n)"),
            ("配方", "x²-\(2*n)x+\(n*n-2)=0", "(x-\(n))²=2", "x=\(n)±√2"),
            ("一般求根", "2x²-3x-\(n)=0", "(4x-3)²=\(9+8*n)", "x=(3±√\(9+8*n))/4"),
            ("重根", "x²+\(2*n)x+\(n*n)=0", "(x+\(n))²=0", "x=-\(n)"),
            ("无实根", "x²+\(n)=0", "x²=-\(n)", "无实根"),
            ("分式括号", "(x+1)²/2=\(2*n*n)", "(x+1)²=\(4*n*n)", "x=\(2*n-1),x=\(-2*n-1)"),
        ]
        case .inequality: return [
            ("正系数", "2x+2>\(2*n)", "2x>\(2*n-2)", "x>\(n-1)"),
            ("负数变号", "-3x+\(3*n)≥0", "-3x≥-\(3*n)", "x≤\(n)"),
            ("双侧移项", "3x-2<x+\(2*n)", "2x<\(2*n+2)", "x<\(n+1)"),
            ("括号分式", "(x-1)/2≤\(n)", "x-1≤\(2*n)", "x≤\(2*n+1)"),
            ("交集为空", "2x>\(2*n);x≤2", "x>\(n);x≤2", "无解"),
        ]
        }
    }

    static func validated(_ skill:Skill, _ n:Int, _ index:Int, _ level:Int) -> Self? {
        guard (3...40).contains(n) else { return nil }
        let rows = templates(skill,n)
        guard rows.indices.contains(index) else { return nil }
        let (name,q,s,a) = rows[index]
        let p = ConfirmedProblem(question:q,steps:[s],finalAnswer:a)
        let domain:MathDomain
        switch skill {
        case .equation,.transpose: domain = .linear
        case .system: domain = .system
        case .quadratic: domain = .quadratic
        case .factor: domain = .factor
        case .inequality: domain = .inequality
        default: domain = .expression
        }
        guard MathDomain.classify(q) == domain else { return nil }
        let report = MathValidator.validate(p)
        guard report.answer == .correct, report.process == .correct else { return nil }
        return Self(structure:skill.id+"."+name,level:level,problem:p)
    }

    static func pick(_ skill:Skill, level:Int, retest:Bool, original:String?, events:[PracticeEvent]) -> Self? {
        let rows = templates(skill,3)
        guard levels.indices.contains(level) else { return nil }
        var indices = skill == .quadratic ? [[0,1,5],[2,3,6],[3,4,7]][level] : Array(level...level+2)
        if skill == .equation && level == 2 { indices += [5,6] }
        let recent = events.filter { $0.skill == skill && $0.redo != true }
        let ids = recent.compactMap(\.structureID)
        // 错题优先轮到对应技能的常见陷阱，再按最近结构轮换。
        let order = indices.sorted { a,b in
            let left = ids.firstIndex(of:skill.id+"."+rows[a].0) ?? Int.max
            let right = ids.firstIndex(of:skill.id+"."+rows[b].0) ?? Int.max
            if left == right, let original {
                let target = skill == .rational && original.contains("|") ? 3 :
                    (skill == .expand && original.contains("(") ? 0 : -1)
                if a == target || b == target { return a == target && b != target }
            }
            return left == right ? a < b : left > right
        }
        func key(_ text:String) -> String {
            FormulaText.plain(text).filter { !$0.isWhitespace }.replacingOccurrences(of:"−",with:"-").replacingOccurrences(of:"²",with:"^2")
        }
        let exclude = Set([original,skill.example(2)?.question].compactMap { $0.map(key) })
        let seen = Set(events.map { key($0.question) })
        let range = retest ? 21...40 : 3...20
        for index in order {
            for n in range {
                let text = key(templates(skill,n)[index].1)
                if !exclude.contains(text), !seen.contains(text), let item = validated(skill,n,index,level) { return item }
            }
        }
        return nil
    }
}
