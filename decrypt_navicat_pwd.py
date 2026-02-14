"""解密Navicat保存的MySQL密码"""
from Crypto.Cipher import Blowfish
import binascii

def navicat11_decrypt(encrypted_hex):
    """Navicat 11 使用Blowfish加密"""
    key = b'3DC5CA39'
    encrypted = binascii.unhexlify(encrypted_hex)
    
    iv = b'\xff\xff\xff\xff\xff\xff\xff\xff'
    result = b''
    
    cipher = Blowfish.new(key, Blowfish.MODE_ECB)
    cv = iv
    
    blocks = [encrypted[i:i+8] for i in range(0, len(encrypted), 8)]
    for block in blocks:
        # 如果块不足8字节，补齐
        if len(block) < 8:
            block = block + b'\x00' * (8 - len(block))
        decrypted_block = cipher.decrypt(block)
        # XOR with cv
        plain = bytes(a ^ b for a, b in zip(decrypted_block, cv))
        cv = bytes(a ^ b for a, b in zip(block, cv))
        result += plain
    
    # 去除尾部的空字节
    return result.rstrip(b'\x00').decode('utf-8', errors='ignore')

def navicat12_decrypt(encrypted_hex):
    """Navicat 12+ 使用AES加密"""
    from Crypto.Cipher import AES
    key = b'libcckeylibcckey'
    iv = b'libcciv libcciv '
    encrypted = binascii.unhexlify(encrypted_hex)
    cipher = AES.new(key, AES.MODE_CBC, iv)
    decrypted = cipher.decrypt(encrypted)
    pad_len = decrypted[-1]
    if pad_len > 16:
        return decrypted.rstrip(b'\x00').decode('utf-8', errors='ignore')
    return decrypted[:-pad_len].decode('utf-8', errors='ignore')

encrypted = '15057D7BA390'
print(f'加密密码: {encrypted}')
print(f'密码长度: {len(encrypted)} 字符 ({len(encrypted)//2} 字节)')

print('\n--- 尝试 Navicat 11 Blowfish 解密 ---')
try:
    pwd = navicat11_decrypt(encrypted)
    print(f'解密结果: [{pwd}]')
except Exception as e:
    print(f'失败: {e}')

print('\n--- 尝试 Navicat 12+ AES 解密 ---')
try:
    pwd = navicat12_decrypt(encrypted)
    print(f'解密结果: [{pwd}]')
except Exception as e:
    print(f'失败: {e}')
