# -*- coding: utf-8 -*-
"""MCP stdio 端到端验收：真实启动 ZPromptCLI.exe --mcp-stdio，逐行 JSON-RPC 2.0 往返。
用法：python scripts\\mcp_e2e.py
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
EXE = os.path.join(ROOT, 'build', 'bin', 'laz', 'ZPromptCLI.exe')
DATA = os.path.join(ROOT, 'build', 'mcp_data')

RESULTS = []


def check(name, ok, detail=''):
    RESULTS.append((name, bool(ok)))
    print(('PASS ' if ok else 'FAIL ') + name + ((' | ' + str(detail)) if detail else ''))
    sys.stdout.flush()


class Mcp:
    def __init__(self, data_dir):
        self.p = subprocess.Popen([EXE, '--mcp-stdio', '--data=' + data_dir],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE)
        self.nid = 0

    def rpc(self, method, params=None, notify=False):
        self.nid += 1
        msg = {'jsonrpc': '2.0', 'method': method}
        if not notify:
            msg['id'] = self.nid
        if params is not None:
            msg['params'] = params
        line = json.dumps(msg, ensure_ascii=False) + '\n'
        self.p.stdin.write(line.encode('utf-8'))
        self.p.stdin.flush()
        if notify:
            return None
        out = self.p.stdout.readline()
        if not out:
            return {'error': {'message': 'no response'}}
        return json.loads(out.decode('utf-8'))

    def close(self):
        try:
            self.p.stdin.close()
        except Exception:
            pass
        try:
            self.p.wait(timeout=5)
        except Exception:
            self.p.kill()


def main():
    if os.path.isdir(DATA):
        shutil.rmtree(DATA)
    os.makedirs(DATA)
    m = Mcp(DATA)
    try:
        r = m.rpc('initialize', {'protocolVersion': '2024-11-05', 'capabilities': {},
                                 'clientInfo': {'name': 'mcp-e2e', 'version': '1.0'}})
        res = r.get('result', {})
        check('initialize', res.get('serverInfo', {}).get('name') == 'z-prompt-studio', res.get('serverInfo'))
        m.rpc('notifications/initialized', notify=True)
        r = m.rpc('ping')
        check('ping', r.get('result') == {} or 'result' in r, r)

        r = m.rpc('tools/list')
        tools = [t['name'] for t in r.get('result', {}).get('tools', [])]
        check('tools_list_count_8', len(tools) == 8, tools)
        check('tools_names', set(tools) == {
            'prompt_list', 'prompt_search', 'prompt_add', 'prompt_get',
            'prompt_delete', 'prompt_polish', 'prompt_transcribe', 'prompt_route'}, tools)

        r = m.rpc('tools/call', {'name': 'prompt_add', 'arguments': {
            'title': 'MCP验收：周报', 'body': '请把 {{要点}} 扩写成结构化周报，分三部分输出。',
            'tags': 'mcp,周报', 'source': 'mcp'}})
        text = r['result']['content'][0]['text']
        check('tool_add', not r['result'].get('isError'), text[:60])
        item = json.loads(text)
        new_id = item.get('id')
        check('tool_add_id', isinstance(new_id, int) and new_id > 0, new_id)

        r = m.rpc('tools/call', {'name': 'prompt_search', 'arguments': {'query': '周报'}})
        text = r['result']['content'][0]['text']
        found = json.loads(text)
        check('tool_search_hit', len(found) == 1 and found[0]['id'] == new_id, len(found))

        r = m.rpc('tools/call', {'name': 'prompt_get', 'arguments': {'id': new_id}})
        text = r['result']['content'][0]['text']
        got = json.loads(text)
        check('tool_get', got.get('title') == 'MCP验收：周报', got.get('title'))

        r = m.rpc('tools/call', {'name': 'prompt_polish', 'arguments': {
            'text': '帮我写个周报，嗯，要三点，大概两百字', 'style': 'structured'}})
        text = r['result']['content'][0]['text']
        check('tool_polish_structured', '【目标】' in text and '【要求】' in text, text[:50].replace('\n', ' '))

        r = m.rpc('tools/call', {'name': 'prompt_polish', 'arguments': {
            'text': '写一封邮件给客户，说明交付延期一周', 'style': 'role'}})
        text = r['result']['content'][0]['text']
        check('tool_polish_role', len(text) > 20, text[:50].replace('\n', ' '))

        r = m.rpc('tools/call', {'name': 'prompt_list', 'arguments': {'tag': '周报'}})
        text = r['result']['content'][0]['text']
        listed = json.loads(text)
        check('tool_list_by_tag', len(listed) == 1 and listed[0]['id'] == new_id, len(listed))

        r = m.rpc('tools/call', {'name': 'prompt_delete', 'arguments': {'id': new_id}})
        text = r['result']['content'][0]['text']
        check('tool_delete', ('deleted' in text) and not r['result'].get('isError'), text[:40])

        r = m.rpc('tools/call', {'name': 'prompt_search', 'arguments': {'query': '周报'}})
        text = r['result']['content'][0]['text']
        check('tool_search_after_delete', json.loads(text) == [], text[:40])

        r = m.rpc('tools/call', {'name': 'no_such_tool', 'arguments': {}})
        check('unknown_tool_is_error', r.get('result', {}).get('isError') is True)
    finally:
        m.close()

    fails = sum(1 for _, ok in RESULTS if not ok)
    print('---')
    print('TOTAL=%d FAILS=%d' % (len(RESULTS), fails))
    print('MCP_E2E_OK' if fails == 0 else 'MCP_E2E_FAILED')
    return 0 if fails == 0 else 1


if __name__ == '__main__':
    sys.exit(main())