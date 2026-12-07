# -*- coding: utf-8 -*-
"""Mô phỏng ĐÚNG công thức trong sara_portrait_mesh.dart để đo khe miệng.
Không đoán: mọi hằng số chép thẳng từ mã nguồn Dart."""
import math

# --- số liệu Sara (mascot_skin_preference.dart)
mLeft, mRight, mCy, cornerLift = 0.416, 0.604, 0.7215, 0.0210
mCx    = (mLeft + mRight) * 0.5
mHalfW = (mRight - mLeft) * 0.5
mWidth =  mRight - mLeft

KCOLS, LCOL, CCOL, RCOL = 20, 5, 10, 15
PX = 512.0   # ảnh 512

def u_cols():
    u = [0.0]*(KCOLS+1)
    u[0],u[1],u[2] = 0.0, 0.13, 0.25
    u[3],u[4] = mLeft-0.072, mLeft-0.030
    u[LCOL] = mLeft
    for c in range(LCOL+1, RCOL):
        u[c] = mLeft + mWidth*((c-LCOL)/(RCOL-LCOL))
    u[RCOL] = mRight
    u[16],u[17],u[18],u[19],u[20] = mRight+0.030, mRight+0.072, 0.75, 0.87, 1.0
    return u

def seam(jaw_open, lip_round=0.0, lip_spread=0.0, fix=False):
    """Trả về [(x_px, y_trên_px, y_dưới_px, hở_px)] cho các cột trong miệng."""
    U = u_cols()
    raw   = jaw_open
    apertureNorm = (mWidth*0.44) * raw
    horiz = 1.0 - 0.31*lip_round + 0.14*lip_spread
    cornerRelax = cornerLift * min(max(0.65*lip_round + 0.38*raw - 0.22*lip_spread, 0.0), 0.85)
    out=[]
    for c in range(LCOL, RCOL+1):
        u = U[c]
        t = max(-1.0, min(1.0, (u-mCx)/mHalfW)); tSq = t*t
        inMouth = (c > LCOL) and (c < RCOL)          # ← ĐÚNG NHƯ CODE
        envU = (1-tSq)**1.25 * (1-0.10*math.exp(-tSq*20.0)) if inMouth else 0.0
        envL = (1-tSq)**1.08 if inMouth else 0.0
        vSeam = mCy - cornerLift*tSq
        dyU = -0.22*apertureNorm*envU
        dyL =  0.78*apertureNorm*envL
        dx  = (u-mCx)*(horiz-1.0)*math.exp(-((u-mCx)/(mWidth*0.94))**2*0.82)
        yU, yL = vSeam+dyU, vSeam+dyL
        # hạ khóe cười tĩnh (áp cho cả hai mép như code)
        zone = tSq*math.exp(-((u-mCx)/(mWidth*0.94))**2*0.82)
        yU += cornerRelax*zone; yL += cornerRelax*zone

        if fix:   # ---- ĐỀ XUẤT: khóe miệng DỊCH CHUYỂN (vẫn khép kín)
            cornerW = tSq**1.6                        # chỉ mạnh ở sát khóe
            dyCorner = apertureNorm*(0.30*raw)*cornerW        # khóe trôi xuống
            dxCorner = -math.copysign(1,t)*mWidth*(0.085*lip_round - 0.055*lip_spread)*cornerW
            yU += dyCorner; yL += dyCorner; dx += dxCorner
            # khe không bao giờ bằng 0 tuyệt đối ở trong lòng miệng
            if inMouth:
                floor = apertureNorm*0.06*(1-tSq)**0.5
                if yL-yU < floor: yL = yU + floor
        out.append(((u+dx)*PX, yU*PX, yL*PX, (yL-yU)*PX))
    return out

def bang(title, rows):
    print(f'\n{title}')
    print('  cột  u→x(px)   hở(px)')
    for i,(x,yu,yl,h) in enumerate(rows):
        c = LCOL+i
        tag = ' ←KHÓE TRÁI' if c==LCOL else (' ←KHÓE PHẢI' if c==RCOL else '')
        print(f'   {c:2d}  {x:7.1f}  {h:6.2f}{tag}')

if __name__ == '__main__':
    print('SARA — há hàm tối đa (jawOpen = 1.0), âm "AA"')
    bang('HIỆN TẠI (code đang chạy)', seam(1.0))
    bang('ĐỀ XUẤT (khóe miệng dịch chuyển)', seam(1.0, fix=True))
