#if os(iOS)
import Foundation

struct Concept: Identifiable {
    let id, name: String
    let parents: [String]
    let skill: Skill?
    let plain, rule, example, trap, guide, ask: String
    let group: Int
    static let groups = ["数与运算","代数式与整式","乘法与分解","方程","不等式","数学推理"]
    static let all: [Concept] = {
        var result = [Concept]()
        for (g, block) in syllabus.components(separatedBy:"\n#\n").enumerated() {
            for line in block.split(separator:"\n") {
                let f = line.components(separatedBy:"~")
                result.append(Concept(id:f[0],name:f[1],parents:f[2].split(separator:",").map(String.init),
                    skill:Skill(rawValue:f[3]),plain:f[4],rule:f[5],example:f[6],trap:f[7],guide:f[8],ask:f[9],group:g))
            }
        }
        return result
    }()
    static func related(_ row: Homework) -> [Concept] {
        let tags = Set(row.skills.map(\.id))
        return all.filter { tags.contains($0.id) || ($0.id == "distribute" && row.current.cause == "ET03" && row.current.reliableError) }
    }
    private static let syllabus = """
integers~正负数与整数~~integers~正负号表示相反方向~同号相乘为正，异号为负~(-3)×(-2)=6~把负负相乘写成负~用撤销两次扣分说明增加~撤销扣分是什么方向？
absolute~绝对值~integers~absolute~到原点有多远~距离非负~|-5|=5，因为距零五格~把距离写成负数~画数轴再数格子~哪两个数距零三格？
rational~有理数与分数~integers~rational~能写成两个整数的比~分母非零，通分再相加~1/2+1/3=3/6+2/6=5/6~直接加分母~用同样大的披萨切成六份~为什么要切成同样大小？
power~整数幂~rational~power~正整数次幂表示重复相乘~先看底数范围~(-3)²=(-3)×(-3)=9~混淆 -3² 和 (-3)²~把每个底数圈起来~负号在括号里吗？
root~平方根~power~root~从正方形面积找边长~算术平方根取非负值~√49=7，因为 7²=49~给根号值加正负号~画面积为九的正方形~边长能是负数吗？
#
algebra~代数式~rational~-~用字母记录数量关系~代入时保留括号~a=-2 时 3a+1=3×(-2)+1=-5~漏掉乘号含义~用单价乘件数举例~字母表示什么量？
mono~单项式~algebra,power~-~数与字母的乘积~次数取字母指数之和~-2a²b 的系数是 -2，次数是 2+1=3~把系数也算进次数~把数字和字母分开圈~b 的指数是多少？
poly~多项式~mono~-~几个单项式相加~分项要带符号~a²-3a+2 分成 a²、-3a、2~遗漏负号~每项连同前面的符号装进小盒~第二项是什么？
combine~合并同类项~poly~combine~同种数量才可相加~字母与指数相同，只加系数~2a+3a-a=(2+3-1)a=4a~把指数也相加~用几袋同样的苹果说明~a 与 a² 能合并吗？
expand~去括号~distribute~expand~把括号外的乘数分给每项~减括号相当于乘负一~3-(a-2)=3-a+2=5-a~第二项漏变号~给每一项画一支箭头~负一乘负二是多少？
simplify~整式化简~expand,combine~expand~把表达式写得更简洁~先展开再合并~2(a+1)+a=2a+2+a=3a+2~把不同类项相加~先展开再用颜色分组~还有同类项吗？
#
distribute~分配律~algebra~expand~每一份都乘相同倍数~a(b+c)=ab+ac~3(x+4)=3x+12~只乘第一项~三袋里每袋有一盒和四支笔~散装笔共有几支？
product~平方差公式~distribute~product~和与差相乘~(a+b)(a-b)=a²-b²~11×9=(10+1)(10-1)=100-1=99~第二项漏平方~展开并划掉相反的两项~中间两项去哪了？
square~完全平方公式~distribute~-~两个相同的和相乘~(a+b)²=a²+2ab+b²~(x+3)²=x²+6x+9~漏掉交叉项~把正方形切成四块~两个长方形面积共多少？
common~提公因式~distribute~-~找到每一项都有的因子~分配律反向使用~6a+9=3(2a+3)~提完漏写一~先把数字拆成乘积~每项都有几倍？
factor~因式分解~common,product~factor~把加减式还原成乘积~先看公因式，再看公式~x²-16=x²-4²=(x+4)(x-4)~停留在加减式~让孩子乘回去验证~展开后等于原式吗？
#
balance~等式性质~algebra~equation~等号两侧像平衡秤~两边同除同一非零数仍相等~3a=12，两边除以 3 得 a=4~只除一边~两盘同时拿走等重物品~怎样保持平衡？
transpose~移项~balance~transpose~把未知项放到同侧~两边同时加减同一项~3x=x+8，得 2x=8，所以 x=4~移项忘变号~写出两边减 x 的过程~右边减去什么？
equation~一元一次方程~transpose,expand~equation~只有一个未知数且最高一次~化简后隔离未知数~2a+3=9，2a=6，a=3~最后忘除系数~把结果代回去比较两边~左右同为多少？
system~二元一次方程组~equation~system~两个条件同时满足~用一对数检验两式~x+y=5，x-y=1，相加得 2x=6，故 x=3，y=2~只写一个数~用总数和相差数讲解~两个条件都符合吗？
eliminate~消元法~system~system~相加减消去一个字母~对等式两侧做同样运算~a+b=8，a-b=2，得 2a=10，故 a=5，b=3~相减漏括号~对齐字母并圈相反项~哪个量抵消了？
quadratic~一元二次方程~factor,root,equation~quadratic~未知数最高为二次~乘积为零至少一个因式为零~x²=9，(x+3)(x-3)=0，所以 x=3 或 x=-3~漏掉一个根~逐个检查哪个因式可以为零~另一个数的平方也是九吗？
#
compare~不等式性质~integers~-~比较两个量的大小~两边同加一个数方向不变~2<5，同加三得 5<8~把不等当等式~数轴上两点一起平移~谁仍在右边？
shift~不等式移项~compare,transpose~inequality~把相同类型的项放在一起~两边同时减去同一个数~x+3>7，所以 x>4~移动常数不变号~把两边减三写完整~哪一项变成零？
inequality~负数变号~shift~inequality~乘除负数会反转大小~不等号方向要改变~-2x>6，同除以 -2 得 x<-3~仍用大于号~在数轴上把两点关于零翻转~负五和负二谁大？
interval~不等式组~inequality~-~同时满足全部限制~取解集交集~x>1 且 x≤4 得 1<x≤4~取了并集~画两段线找重合部分~端点四能取吗？
#
reason~因果与推理~algebra~-~从依据走向结论~条件充分才可推出结论~∵ a=2，∴ a²=4~把因果倒过来~让孩子说出每步依据~平方得四一定是二吗？
equiv~等价变形~reason,balance~-~前后可以互推~变形不能增加或遗漏解~2x=6 ⇔ x=3，两边同除以二~随意除以未知数~问能否倒着做回去~除数可能为零吗？
identity~恒等式~equiv,distribute~-~所有允许取值都成立~可展开一侧得到另一侧~2(a+1)-2a=2a+2-2a=2~只验证一个数~比较代入一次和一般推导~字母换值结论会变吗？
parity~奇偶性~reason~-~整数按除二余数分组~偶数写作 2k，奇数写作 2k+1，k 为整数~两个奇数相加为 2m+1+2n+1=2(m+n+1)，所以是偶数~用同一个字母表示任意两个奇数~用配对后剩下的两颗豆子说明~剩下的能配成一对吗？
divide~整除性~parity,common~-~能分完且无余数~写成整数倍~整数 n 满足 6n+3=3(2n+1)，故能被三整除~不说明变量是整数~先圈出共同的倍数~括号内为什么是整数？
exists~存在与反例~reason~-~存在只需一个有效实例~一个反例可否定全称命题~取 n=2，n²=4 是偶数，故并非所有整数平方都是奇数~用一个正例证明全部~让孩子找一个例外~题目说任意还是存在？
contradiction~反证法~reason,parity~-~假设相反结论再找矛盾~排除否定命题~若最大整数为 n，则 n+1 更大，矛盾，故不存在最大整数~没有说明矛盾在哪~先假设找到了最大的整数~再加一会怎样？
cases~分类讨论~reason,absolute~-~按条件分开处理~覆盖全部可能再汇总~|a|=2 时，非负情形 a=2，负数情形 a=-2，故有两解~漏掉边界~先画分界点~零归在哪一类？
"""
}
#endif
