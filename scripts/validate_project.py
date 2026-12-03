#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""夏末邮局 · 工程自检脚本（v0.7）
用法：python3 scripts/validate_project.py
校验：JSON 解析 / 时间轴条目类型 / 机关·背景·信件·BGM·SFX·粒子·染色引用 /
     对话日志 LOG 连续性 / 每日结尾结构（end 收尾）/ GDScript 雷区扫描。
"""

import json
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

VALID_TYPES = {'narrate', 'say', 'bg', 'tint', 'sat', 'bgm', 'sfx', 'particles', 'transition',
               'set', 'log', 'intervention', 'micro', 'letter', 'choice', 'ending', 'end'}
MICROS = {'umbrella', 'feed_cat', 'sort_letters', 'well_melon', 'cut_melon', 'stamp_album',
          'cancel_stamp', 'wash_bag', 'splash_boots', 'count_lights', 'firefly_sign',
          'stamp_rite', 'polish_stamp', 'polish_box', 'drop_letter', 'ink_bloom',
          'listen_cicada', 'open_box', 'tear_calendar', 'boots_bloom', 'stick_stamps'}
BGS = {'bg_room', 'bg_alley', 'bg_office', 'bg_title', 'bg_road', 'bg_well', 'bg_river', 'bg_hill'}
TINTS = {'none', 'dusk', 'evening', 'rain', 'typhoon', 'grey', 'honey'}
PARTICLES = {'none', 'dust', 'fireflies', 'rain'}
BGMS = {'bgm_title', 'bgm_ying_a', 'bgm_ying_b', 'bgm_ying_c', 'bgm_ying_d', 'amb_rain'}
SFX = {'bell', 'stamp', 'paper', 'click', 'chime', 'plop', 'radio', 'splash',
       'cicada', 'cicada_low', 'tin', 'thunder', 'water'}
TRANSITIONS = {'reveal', 'cover', 'fade_out', 'fade_in'}

errors = []
warnings = []


def check_days():
    day_files = sorted(glob.glob(os.path.join(ROOT, 'data/dialogue/day*.json')),
                       key=lambda p: int(re.search(r'day(\d+)', p).group(1)))
    log_seq = []
    for p in day_files:
        day = int(re.search(r'day(\d+)', os.path.basename(p)).group(1))
        try:
            d = json.load(open(p, encoding='utf-8'))
        except Exception as e:
            errors.append(f"day{day}: JSON 解析失败 {e}")
            continue
        if int(d.get('day', -1)) != day:
            errors.append(f"day{day}: 字段 day={d.get('day')} 与文件名不符")
        entries = d.get('entries', [])
        if not entries or entries[-1].get('type') != 'end':
            errors.append(f"day{day}: 时间轴未以 end 条目收尾")
        has_letter = False
        for i, e in enumerate(entries):
            t = e.get('type')
            if t not in VALID_TYPES:
                errors.append(f"day{day}[{i}]: 未知条目类型 {t}")
                continue
            if t == 'micro' and e.get('id') not in MICROS:
                errors.append(f"day{day}[{i}]: 未注册机关 {e.get('id')}")
            if t == 'bg' and e.get('id') not in BGS:
                errors.append(f"day{day}[{i}]: 未登记背景 {e.get('id')}（检查 Main.gd BG 表）")
            if t == 'tint' and e.get('id') not in TINTS:
                errors.append(f"day{day}[{i}]: 未知染色 {e.get('id')}")
            if t == 'particles' and e.get('id') not in PARTICLES:
                errors.append(f"day{day}[{i}]: 未知粒子 {e.get('id')}")
            if t == 'bgm' and e.get('id') not in BGMS:
                errors.append(f"day{day}[{i}]: 未知 BGM {e.get('id')}")
            if t == 'sfx' and e.get('id') not in SFX:
                errors.append(f"day{day}[{i}]: 未知 SFX {e.get('id')}")
            if t == 'transition' and e.get('kind') not in TRANSITIONS:
                errors.append(f"day{day}[{i}]: 未知转场 {e.get('kind')}")
            if t == 'letter':
                has_letter = True
                lp = os.path.join(ROOT, 'data/letters', f"{e.get('id')}.json")
                if not os.path.exists(lp):
                    errors.append(f"day{day}[{i}]: 缺信件数据 {e.get('id')}")
            if t == 'log':
                log_seq.append((day, e.get('id')))
        if not has_letter:
            warnings.append(f"day{day}: 本日没有读信环节")
    # LOG 连续性
    ids = [lid for _, lid in log_seq]
    nums = sorted(int(lid.split('-')[1]) for lid in ids if '-' in str(lid))
    for a, b in zip(nums, nums[1:]):
        if b - a > 1:
            warnings.append(f"对话日志编号跳号：LOG-{a:02d} → LOG-{b:02d}")
    dup = {x for x in ids if ids.count(x) > 1}
    if dup:
        warnings.append(f"重复收录的日志 id（允许跨日补收）：{sorted(dup)}")


def check_letters():
    for p in sorted(glob.glob(os.path.join(ROOT, 'data/letters/letter*.json'))):
        try:
            l = json.load(open(p, encoding='utf-8'))
        except Exception as e:
            errors.append(f"{os.path.basename(p)}: JSON 解析失败 {e}")
            continue
        for field in ('title', 'date', 'body'):
            if not str(l.get(field, '')).strip():
                errors.append(f"{os.path.basename(p)}: 缺字段 {field}")
        for b in l.get('blooms', []):
            if not all(k in b for k in ('x', 'y', 'r')):
                errors.append(f"{os.path.basename(p)}: blooms 条目缺 x/y/r")


def check_gd_remarks():
    """GDScript 雷区扫描：Variant 推断、循环外 continue、float%int。
    规则：game.X / event.X 只有被「类型化内建函数」包裹或作为三分支条件时才是安全的
    （sin/clampf 等有确定返回类型；构造函数返回构造类型；分支条件不影响结果类型）。"""
    safe_funcs = {'sin', 'cos', 'tan', 'atan2', 'absf', 'abs', 'clampf', 'lerpf', 'minf',
                  'maxf', 'fmod', 'sqrt', 'pow', 'floorf', 'ceilf', 'roundf', 'snappedf',
                  'float', 'int', 'Vector2', 'Rect2', 'Color', 'Vector3', 'PackedVector2Array',
                  'deg_to_rad', 'rad_to_deg', 'posmod', 'wrapi', 'wrapf'}

    def operand_safe(expr: str, local_funcs: set) -> bool:
        expr = expr.strip()
        if re.match(r'^(Vector2|Rect2|Color|Vector3|PackedVector2Array)\(', expr):
            return True
        events = [m.start() for m in re.finditer(r'(?:game|event)\.\w+', expr)]
        if not events:
            return True
        # 判定：Variant 是否「逃逸」到表达式顶层。
        # 被任何一个有确定返回类型的调用（类型化内建 / 构造函数 / 本文件带 -> Type 的函数）
        # 包裹的 game.X / event.X 都会在运行期被安全转换，不破坏 := 推断；
        # 只有裸露在算术/方法链中（上方全是无名括号）的 Variant 才会导致无法推断。
        captures = {}
        stack = []
        event_set = set(events)
        i = 0
        while i < len(expr):
            c = expr[i]
            if c == '(':
                k = i - 1
                while k >= 0 and (expr[k].isalnum() or expr[k] == '_'):
                    k -= 1
                stack.append(expr[k + 1:i])
            elif c == ')':
                if stack:
                    stack.pop()
            elif i in event_set:
                captures[i] = list(stack)
            i += 1
        for s in events:
            ctx_list = captures.get(s, [])
            if not any(ctx in safe_funcs or ctx in local_funcs for ctx in ctx_list):
                return False
        return True

    def expr_safe(expr: str, local_funcs: set) -> bool:
        expr = expr.strip()
        if re.match(r'^(Vector2|Rect2|Color|Vector3|PackedVector2Array)\(', expr):
            return True
        if ' if ' in expr and ' else ' in expr:
            b1, rest = expr.split(' if ', 1)
            cond, b2 = rest.split(' else ', 1)
            return operand_safe(b1, local_funcs) and operand_safe(b2, local_funcs)
        return operand_safe(expr, local_funcs)

    for p in glob.glob(os.path.join(ROOT, 'scripts/**/*.gd'), recursive=True):
        src = open(p, encoding='utf-8').read().splitlines()
        # 本文件带返回类型标注的函数：调用它们（Variant 实参）不会破坏 := 推断
        local_funcs = set(re.findall(r'func\s+(\w+)\([^)]*\)\s*->\s*\w+', '\n'.join(src)))
        for i, line in enumerate(src, 1):
            s = line.strip()
            if s.startswith('#'):
                continue
            m = re.match(r'var \w+ := (.+)$', s)
            if m and re.search(r'(?:game|event)\.\w+', m.group(1)):
                if not expr_safe(m.group(1), local_funcs):
                    errors.append(f"{os.path.relpath(p, ROOT)}:{i}: Variant 参与 := 推断（显式标注类型或包裹类型化函数）→ {s[:64]}")
            if re.search(r'float\([^)]*\) % \d', s):
                errors.append(f"{os.path.relpath(p, ROOT)}:{i}: float % int（用 fmod 或统一浮点）")


def main():
    check_days()
    check_letters()
    check_gd_remarks()
    print('=== 夏末邮局 工程自检 ===')
    if errors:
        print(f'\n[错误] {len(errors)} 条：')
        for e in errors:
            print('  ✗', e)
    if warnings:
        print(f'\n[提醒] {len(warnings)} 条：')
        for w in warnings:
            print('  !', w)
    if not errors and not warnings:
        print('全部通过：JSON / 引用 / LOG 连续性 / GDScript 雷区')
    elif not errors:
        print('\n无错误，仅提醒。')
    sys.exit(1 if errors else 0)


if __name__ == '__main__':
    main()
