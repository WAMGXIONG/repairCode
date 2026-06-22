# _*_ coding:utf-8 _*_
# 开发人员: wangxiong
# 创建时间: 2026/5/29 上午11:16
# 文件名称: 111

import subprocess



of_s = "Please enter a string > The number of syllables is 4"
of_f = "Please enter a string > The number of syllables is 5"
mrResult = subprocess.run(["python", "./syllables-test/tests/syllablesMR2.py", of_s, of_f], text=True,
                          capture_output=True)

print(mrResult)