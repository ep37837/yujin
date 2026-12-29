怪物 3D 模型（暂定占位，后续会替换）
====================================

这些模型仅用于验证「3D 模型接入流程」（加载 / 归一化 / 动作 / 朝向 / 受击与蓄力着色），
不是最终美术，后面会大改或替换成专属模型（大 BOSS 计划用 AI 生成专属模型）。

来源：Quaternius《Ultimate Monsters》包（CC0 公共领域，可商用、无需署名）
     通过 Poly Pizza 下载：https://poly.pizza/bundle/Ultimate-Monsters-Bundle-5oyGWAmOB6

文件对应关系（与 scripts/enemy.gd 的 Kind 枚举顺序一致）：
  slime.glb ← Pink Slime   （史莱姆）
  bat.glb   ← Birb         （蝙蝠占位）
  mage.glb  ← Wizard       （法师）
  brute.glb ← Orc Enemy    （蛮兽）
  boss.glb  ← Demon        （大 BOSS 占位，后续替换为 AI 生成模型）

替换规则（见 scripts/enemy.gd）：
  - 保持同名同目录即可直接替换；模型脚底大致在原点、高度方向为 +Y。
  - 模型自动按包围盒最大边缩放到该怪物的设定高度（sprite_height），无需手动对尺寸。
  - 动画按名称后缀自动匹配：Idle / Walk(或 Fast_Flying) / Bite_Front(或 Punch、Headbutt) /
    HitRecieve(或 HitReact) / Death；没有动画的静态模型也能用（会静止显示）。
  - 删除某个 glb 时会自动回退到 assets/sprites/ 下的 Sprite3D 贴图。
