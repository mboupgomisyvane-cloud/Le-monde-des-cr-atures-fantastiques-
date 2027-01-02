#!/usr/bin/env python3
"""Verify the original natural narrations, not synthesize system voices."""
import hashlib, pathlib, subprocess
root=pathlib.Path(__file__).resolve().parents[1]
expected={'ar_intro.ogg': '312d0e47eaf49be675c8b3fe9b6bdd8a090a1e726b13e9b46d0ee8747ec5846a', 'ar_outro.ogg': '84a714fc00757bc20954914e868417302566793b71e60f1ff2050b7707e19fd9', 'de_intro.ogg': 'e59aed84dccff24505904931861c31fa8bd1b6e696bc6328ee0866ad10bcb1fb', 'de_outro.ogg': '7d54f69bd830e99fcd7d3393916f82d57d252d322f73f95f999642da66020b85', 'en_intro.ogg': '57638dd5f17da09def16a417c0b745af01e6e647b3193d2dbcecbd0ebecb1865', 'en_outro.ogg': '350320b0e36ca3f9e20916cf2143c74d7539c263517518ee1530ae10845d0ba6', 'es_intro.ogg': 'b2937f860682901c4731d015494f55b4866d44efb9536f5d97f596fd7d4e03b6', 'es_outro.ogg': '6a79adbaf93789683ef1cc4677f6caba49bb3391a7da6046bbb56a54efb32660', 'fr_intro.ogg': '0f0b1627d9adf9c7db02cac63af51b7d290b25e1df0e3aaaf49689a1f4f03a6b', 'fr_outro.ogg': '6fc8805cb82c18669e769194242c7b496158ee379f40d97dea89c6c6901f3479', 'ja_intro.ogg': '27eb3dc0122fb2f3ee5bab7bf4eac09bb6009b559685038cecc69f8184f70a64', 'ja_outro.ogg': '2910428ac02f593fe18ea5d19819a32bf26f8ccd1e7b58bf6b1e3c5f62722c56', 'ko_intro.ogg': '2d504cd5d3a6af02e06402700074599fbf5cc778aa63ca11abc38fd5d0f53fd8', 'ko_outro.ogg': '5bf46be4bfa01d41f04843642a99d86a966982355ec3eee04ae2ad10591541e5', 'pt_intro.ogg': '0111c4a9da298c3ade1f6f0886a6a5c37072e1ac2332579dfac7ecb60a1af540', 'pt_outro.ogg': 'b86b765a5b0204725cb87ac85f5aff3ebf3088657bfea00642b33576ecc07506', 'zh_intro.ogg': 'a95463a2e8fa4fd280253987838232964f85c721fabbc56c27ad6fa94a3503fa', 'zh_outro.ogg': '5717916b73dd07a8beb500b016d951222171c9b9207215f9459283ff7f9eb159'}
assert len(expected)==18
for name,sha in expected.items():
    p=root/'assets/bonus/voices'/name
    assert hashlib.sha256(p.read_bytes()).hexdigest()==sha, name
    subprocess.run(['ffmpeg','-v','error','-i',str(p),'-f','null','-'],check=True)
print("BONUS 18 NATURAL RECORDED VOICE CLIPS PASS")
