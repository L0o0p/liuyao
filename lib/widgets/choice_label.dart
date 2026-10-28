/// 五行、阴阳单独作为选项时，在字前加图案，避免字形相近看错。
const choiceMarks = {
  '木': '🪵',
  '火': '🔥',
  '土': '🪨',
  '金': '🪓',
  '水': '💦',
  '阳': '☀️',
  '阴': '🌙',
};

String choiceLabel(String option) {
  final mark = choiceMarks[option];
  if (mark == null) return option;
  return '$mark $option';
}
