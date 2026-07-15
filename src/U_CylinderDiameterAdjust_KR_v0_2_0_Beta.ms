/*
    U Cylinder Diameter Adjust KR
    Version: 0.2.0-beta
    Target: Autodesk 3ds Max 2023
    Distribution: Test beta
*/

try(destroyDialog U_CDA_Roll)catch()

global U_CDA_Roll
global U_CDA_VERSION = "0.2.0-beta"
global U_CDA_TITLE = "원통 지름 변경 v0.2.0-beta"
global U_CDA_LastStatus = "대기"

fn UCDA_SetStatus msg =
(
    U_CDA_LastStatus = msg as string
    try
    (
        if U_CDA_Roll != undefined do U_CDA_Roll.lblStatus.text = U_CDA_LastStatus
    )catch()
    format "[원통 지름 변경] %\n" U_CDA_LastStatus
)

fn UCDA_IsEditablePoly node =
(
    local result = false

    if isValidNode node do
    (
        try(result = (classOf node == Editable_Poly))catch(result = false)
        if not result do try(result = (classOf node.baseObject == Editable_Poly))catch(result = false)
        if not result do try(result = (isKindOf node.baseObject Editable_Poly))catch(result = false)
    )

    result
)

fn UCDA_HasModifierStack node =
(
    local modifierCount = 0
    try(modifierCount = node.modifiers.count)catch(modifierCount = 0)
    modifierCount > 0
)

fn UCDA_GetAbsoluteScale node =
(
    local scaleValue = [1,1,1]
    try(scaleValue = node.scale)catch(scaleValue = [1,1,1])
    [abs scaleValue.x, abs scaleValue.y, abs scaleValue.z]
)

fn UCDA_HasUnitScale node tolerance:0.001 =
(
    local scaleValue = UCDA_GetAbsoluteScale node
    ((abs (scaleValue.x - 1.0)) <= tolerance) and \
    ((abs (scaleValue.y - 1.0)) <= tolerance) and \
    ((abs (scaleValue.z - 1.0)) <= tolerance)
)

fn UCDA_GetTarget =
(
    if selection.count != 1 then
    (
        messageBox "Editable Poly 오브젝트 1개를 선택하세요." title:U_CDA_TITLE
        undefined
    )
    else
    (
        local obj = selection[1]
        if not (UCDA_IsEditablePoly obj) then
        (
            messageBox "Editable Poly만 지원합니다." title:U_CDA_TITLE
            undefined
        )
        else if UCDA_HasModifierStack obj then
        (
            messageBox "Modifier Stack이 있는 오브젝트는 지원하지 않습니다.\n복제본에서 Collapse 후 다시 실행하세요." title:U_CDA_TITLE
            undefined
        )
        else if not (UCDA_HasUnitScale obj) then
        (
            local scaleValue = UCDA_GetAbsoluteScale obj
            local scaleText = (formattedPrint scaleValue.x format:".3f") + ", " + \
                              (formattedPrint scaleValue.y format:".3f") + ", " + \
                              (formattedPrint scaleValue.z format:".3f")
            messageBox ("오브젝트 Scale이 100%가 아닙니다.\n현재 Scale: " + scaleText + "\nReset XForm 후 Editable Poly로 변환해 주세요.") title:U_CDA_TITLE
            undefined
        )
        else obj
    )
)

fn UCDA_SetSubObject obj levelValue =
(
    try(max modify mode)catch()
    try(modPanel.setCurrentObject obj)catch()
    try(subObjectLevel = levelValue)catch()
)

fn UCDA_NormalizeSafe vec fallback:[0,0,1] =
(
    if (length vec) > 0.000001 then (normalize vec) else fallback
)

fn UCDA_CompareAngle a b =
(
    if a[2] < b[2] then -1 else if a[2] > b[2] then 1 else 0
)

fn UCDA_GetEdgeVerts obj edgeIndex =
(
    local verts = #()
    try(verts = (polyOp.getVertsUsingEdge obj edgeIndex) as array)catch(verts = #())
    verts
)

fn UCDA_GetSelectedEdges obj =
(
    local edgeBits = #{}

    try(edgeBits = polyOp.getEdgeSelection obj)catch(edgeBits = #{})
    if edgeBits == undefined do edgeBits = #{}

    if edgeBits.numberSet == 0 and (subObjectLevel == 2 or subObjectLevel == 3) do
    (
        try(edgeBits = obj.EditablePoly.GetSelection #Edge)catch(edgeBits = #{})
        if edgeBits == undefined do edgeBits = #{}
    )

    if edgeBits.numberSet == 0 and (subObjectLevel == 2 or subObjectLevel == 3) do
    (
        try(edgeBits = obj.EditablePoly.GetSelection #CurrentLevel)catch(edgeBits = #{})
        if edgeBits == undefined do edgeBits = #{}
    )

    if edgeBits.numberSet == 0 and subObjectLevel == 3 do
    (
        try
        (
            obj.EditablePoly.ConvertSelection #Border #Edge
            edgeBits = obj.EditablePoly.GetSelection #Edge
            obj.EditablePoly.ConvertSelection #Edge #Border
            subObjectLevel = 3
        )
        catch(edgeBits = #{})
        if edgeBits == undefined do edgeBits = #{}
    )

    edgeBits
)

fn UCDA_GetSelectedVertsSmart obj =
(
    local vertBits = #{}

    try(vertBits = polyOp.getVertSelection obj)catch(vertBits = #{})
    if vertBits == undefined do vertBits = #{}

    if vertBits.numberSet == 0 do
    (
        local edgeBits = UCDA_GetSelectedEdges obj
        if edgeBits.numberSet > 0 do
        (
            try(vertBits = polyOp.getVertsUsingEdge obj edgeBits)catch(vertBits = #{})
            if vertBits == undefined do vertBits = #{}
        )
    )

    vertBits
)

fn UCDA_GetAveragePoint obj vertBits =
(
    local center = [0,0,0]
    local countValue = 0

    for v in vertBits do
    (
        local p = [0,0,0]
        try(p = polyOp.getVert obj v)catch(p = [0,0,0])
        center += p
        countValue += 1
    )

    if countValue > 0 then (center / countValue) else [0,0,0]
)

fn UCDA_GetEdgesInsideVerts obj vertBits =
(
    local outEdges = #{}
    local candidateEdges = #{}

    for v in vertBits do
    (
        try(candidateEdges += polyOp.getEdgesUsingVert obj v)catch()
    )

    for e in candidateEdges do
    (
        local ev = UCDA_GetEdgeVerts obj e
        if ev.count == 2 do
        (
            if vertBits[ev[1]] and vertBits[ev[2]] do outEdges[e] = true
        )
    )

    outEdges
)

fn UCDA_GetVertComponents obj vertBits =
(
    local components = #()
    local edgeBits = UCDA_GetEdgesInsideVerts obj vertBits

    if edgeBits.numberSet == 0 then
    (
        append components vertBits
    )
    else
    (
        local remaining = copy vertBits

        for seedVert in vertBits do
        (
            if remaining[seedVert] do
            (
                local component = #{}
                local queue = #(seedVert)
                remaining[seedVert] = false

                while queue.count > 0 do
                (
                    local currentVert = queue[queue.count]
                    deleteItem queue queue.count
                    component[currentVert] = true

                    local connectedEdges = #{}
                    try(connectedEdges = polyOp.getEdgesUsingVert obj currentVert)catch(connectedEdges = #{})
                    connectedEdges = connectedEdges * edgeBits

                    for e in connectedEdges do
                    (
                        local ev = UCDA_GetEdgeVerts obj e
                        for nextVert in ev do
                        (
                            if remaining[nextVert] do
                            (
                                remaining[nextVert] = false
                                append queue nextVert
                            )
                        )
                    )
                )

                append components component
            )
        )
    )

    components
)

fn UCDA_IsClosedRingCandidate obj vertBits =
(
    local ok = false

    if vertBits != undefined and vertBits.numberSet >= 3 do
    (
        local edgeBits = UCDA_GetEdgesInsideVerts obj vertBits

        if edgeBits.numberSet == vertBits.numberSet do
        (
            ok = true

            for v in vertBits while ok do
            (
                local degreeCount = 0
                local connectedEdges = #{}

                try(connectedEdges = polyOp.getEdgesUsingVert obj v)catch(connectedEdges = #{})
                connectedEdges = connectedEdges * edgeBits

                for e in connectedEdges do degreeCount += 1
                if degreeCount != 2 do ok = false
            )
        )
    )

    ok
)

fn UCDA_GetPrincipalAxis obj vertBits center =
(
    local minP = [1000000000.0,1000000000.0,1000000000.0]
    local maxP = [-1000000000.0,-1000000000.0,-1000000000.0]
    local axis = [1,0,0]

    for v in vertBits do
    (
        local p = [0,0,0]
        try(p = polyOp.getVert obj v)catch(p = center)

        if p.x < minP.x do minP.x = p.x
        if p.y < minP.y do minP.y = p.y
        if p.z < minP.z do minP.z = p.z
        if p.x > maxP.x do maxP.x = p.x
        if p.y > maxP.y do maxP.y = p.y
        if p.z > maxP.z do maxP.z = p.z
    )

    local ext = maxP - minP
    if ext.y > ext.x and ext.y >= ext.z then axis = [0,1,0]
    else if ext.z > ext.x and ext.z > ext.y then axis = [0,0,1]

    for passIndex = 1 to 12 do
    (
        local nextAxis = [0,0,0]

        for v in vertBits do
        (
            local p = [0,0,0]
            local delta = [0,0,0]

            try(p = polyOp.getVert obj v)catch(p = center)
            delta = p - center
            nextAxis += delta * (dot delta axis)
        )

        if (length nextAxis) > 0.000001 then axis = normalize nextAxis
    )

    UCDA_NormalizeSafe axis fallback:[0,0,1]
)

fn UCDA_SplitComponentByAxis obj vertBits =
(
    local rings = #()

    if vertBits != undefined and vertBits.numberSet >= 3 do
    (
        local center = UCDA_GetAveragePoint obj vertBits
        local axis = UCDA_GetPrincipalAxis obj vertBits center
        local items = #()

        for v in vertBits do
        (
            local p = [0,0,0]
            try(p = polyOp.getVert obj v)catch(p = center)
            append items #(v, dot (p - center) axis)
        )

        qsort items UCDA_CompareAngle

        local maxGap = 0.0
        for i = 1 to (items.count - 1) do
        (
            local gapValue = items[i + 1][2] - items[i][2]
            if gapValue > maxGap do maxGap = gapValue
        )

        if maxGap > 0.000001 do
        (
            local threshold = maxGap * 0.35
            local currentBits = #{}

            for i = 1 to items.count do
            (
                currentBits[items[i][1]] = true

                if i < items.count then
                (
                    local gapValue = items[i + 1][2] - items[i][2]
                    if gapValue > threshold do
                    (
                        if currentBits.numberSet >= 3 do append rings currentBits
                        currentBits = #{}
                    )
                )
                else
                (
                    if currentBits.numberSet >= 3 do append rings currentBits
                )
            )
        )
    )

    rings
)

fn UCDA_GetSelectedRingSets obj vertBits =
(
    local ringSets = #()
    local rejectedComponentCount = 0
    local components = UCDA_GetVertComponents obj vertBits

    for component in components do
    (
        if UCDA_IsClosedRingCandidate obj component then
        (
            append ringSets component
        )
        else
        (
            local splitRings = UCDA_SplitComponentByAxis obj component
            local validSplitRings = #()
            local coveredBits = #{}

            for ringBits in splitRings do
            (
                if UCDA_IsClosedRingCandidate obj ringBits do
                (
                    append validSplitRings ringBits
                    coveredBits += ringBits
                )
            )

            if validSplitRings.count > 0 and coveredBits.numberSet == component.numberSet then
            (
                for ringBits in validSplitRings do append ringSets ringBits
            )
            else
            (
                rejectedComponentCount += 1
            )
        )
    )

    #(ringSets, rejectedComponentCount)
)

fn UCDA_GetRoughNormal obj vertArr center =
(
    local normalValue = [0,0,0]
    local bestLength = 0.0

    if vertArr.count >= 3 do
    (
        local basePoint = [0,0,0]
        try(basePoint = polyOp.getVert obj vertArr[1])catch(basePoint = center)

        for i = 2 to (vertArr.count - 1) do
        (
            local p1 = [0,0,0]
            try(p1 = polyOp.getVert obj vertArr[i])catch(p1 = center)

            for j = (i + 1) to vertArr.count do
            (
                local p2 = [0,0,0]
                local n = [0,0,0]
                local nLength = 0.0

                try(p2 = polyOp.getVert obj vertArr[j])catch(p2 = center)
                n = cross (p1 - basePoint) (p2 - basePoint)
                nLength = length n

                if nLength > bestLength do
                (
                    bestLength = nLength
                    normalValue = n
                )
            )
        )
    )

    UCDA_NormalizeSafe normalValue fallback:[0,0,1]
)

fn UCDA_SortVertsByAngle obj vertArr center axis =
(
    local items = #()
    local axisX = [1,0,0]
    local axisY = [0,1,0]

    if vertArr.count > 0 do
    (
        local p = [0,0,0]
        local delta = [1,0,0]

        try(p = polyOp.getVert obj vertArr[1])catch(p = center + [1,0,0])
        delta = p - center
        axisX = delta - (axis * (dot delta axis))
        axisX = UCDA_NormalizeSafe axisX fallback:(UCDA_NormalizeSafe (cross [0,0,1] axis) fallback:[1,0,0])
        axisY = UCDA_NormalizeSafe (cross axis axisX) fallback:[0,1,0]
    )

    for v in vertArr do
    (
        local p = [0,0,0]
        local delta = [0,0,0]
        local x = 0.0
        local y = 0.0

        try(p = polyOp.getVert obj v)catch(p = center)
        delta = p - center
        x = dot delta axisX
        y = dot delta axisY
        append items #(v, atan2 y x)
    )

    qsort items UCDA_CompareAngle

    for item in items collect item[1]
)

fn UCDA_OrderLoopVerts obj vertBits =
(
    local vertCount = 0
    local edgeBits = UCDA_GetEdgesInsideVerts obj vertBits
    local ordered = #()
    local adj = #()

    try(vertCount = polyOp.getNumVerts obj)catch(vertCount = 0)
    for i = 1 to vertCount do append adj #()

    for e in edgeBits do
    (
        local ev = UCDA_GetEdgeVerts obj e
        if ev.count == 2 and ev[1] <= vertCount and ev[2] <= vertCount do
        (
            if findItem adj[ev[1]] ev[2] == 0 do append adj[ev[1]] ev[2]
            if findItem adj[ev[2]] ev[1] == 0 do append adj[ev[2]] ev[1]
        )
    )

    if edgeBits.numberSet > 0 then
    (
        local firstVert = (vertBits as array)[1]
        local startVert = firstVert
        local foundEndpoint = false

        for v in vertBits while not foundEndpoint do
        (
            if v <= adj.count and adj[v].count == 1 do
            (
                startVert = v
                foundEndpoint = true
            )
        )

        local visited = #{}
        local currentVert = startVert
        local prevVert = 0

        while currentVert > 0 and currentVert <= vertCount and not visited[currentVert] do
        (
            append ordered currentVert
            visited[currentVert] = true

            local nextVert = 0
            for n in adj[currentVert] while nextVert == 0 do
            (
                if n != prevVert and not visited[n] do nextVert = n
            )

            prevVert = currentVert
            currentVert = nextVert
        )
    )

    if ordered.count != vertBits.numberSet do ordered = vertBits as array
    ordered
)

fn UCDA_GetNewellNormal obj orderedVerts =
(
    local normalValue = [0,0,0]
    local countValue = orderedVerts.count

    if countValue >= 3 do
    (
        for i = 1 to countValue do
        (
            local nextIndex = if i < countValue then (i + 1) else 1
            local p1 = [0,0,0]
            local p2 = [0,0,0]

            try(p1 = polyOp.getVert obj orderedVerts[i])catch(p1 = [0,0,0])
            try(p2 = polyOp.getVert obj orderedVerts[nextIndex])catch(p2 = [0,0,0])

            normalValue.x += (p1.y - p2.y) * (p1.z + p2.z)
            normalValue.y += (p1.z - p2.z) * (p1.x + p2.x)
            normalValue.z += (p1.x - p2.x) * (p1.y + p2.y)
        )
    )

    normalValue
)

fn UCDA_GetLoopData obj vertBits =
(
    if vertBits.numberSet < 3 then undefined
    else
    (
        local ordered = UCDA_OrderLoopVerts obj vertBits
        local center = UCDA_GetAveragePoint obj vertBits
        local axis = UCDA_GetNewellNormal obj ordered

        if (length axis) <= 0.000001 do
        (
            axis = UCDA_GetRoughNormal obj (vertBits as array) center
            ordered = UCDA_SortVertsByAngle obj (vertBits as array) center axis
            axis = UCDA_GetNewellNormal obj ordered
        )

        axis = UCDA_NormalizeSafe axis fallback:(UCDA_GetRoughNormal obj (vertBits as array) center)

        local radiusSum = 0.0
        local radiusCount = 0

        for v in vertBits do
        (
            local p = [0,0,0]
            local delta = [0,0,0]
            local radial = [0,0,0]

            try(p = polyOp.getVert obj v)catch(p = center)
            delta = p - center
            radial = delta - (axis * (dot delta axis))

            if (length radial) > 0.000001 do
            (
                radiusSum += length radial
                radiusCount += 1
            )
        )

        if radiusCount == 0 then undefined else #(center, axis, radiusSum / radiusCount, ordered)
    )
)

fn UCDA_MeasureDiameter =
(
    local obj = UCDA_GetTarget()
    if obj == undefined then undefined
    else
    (
        local vertBits = UCDA_GetSelectedVertsSmart obj
        local vertArr = vertBits as array

        if vertArr.count == 2 then
        (
            local p1 = [0,0,0]
            local p2 = [0,0,0]
            local diameterValue = 0.0

            try(p1 = polyOp.getVert obj vertArr[1])catch(p1 = [0,0,0])
            try(p2 = polyOp.getVert obj vertArr[2])catch(p2 = [0,0,0])
            diameterValue = distance p1 p2
            UCDA_SetStatus ("2점 지름: " + (units.formatValue diameterValue))
            diameterValue
        )
        else if vertArr.count < 3 then
        (
            messageBox "지름 측정용 버텍스 2개 또는 링 버텍스 3개 이상을 선택하세요." title:"원통 지름 변경"
            undefined
        )
        else
        (
            local ringResult = UCDA_GetSelectedRingSets obj vertBits
            local ringSets = ringResult[1]
            local rejectedComponentCount = ringResult[2]
            local totalDiameter = 0.0
            local validCount = 0

            if rejectedComponentCount > 0 then
            (
                messageBox "닫힌 원통 링이 아닌 선택이 포함되어 있습니다.\n한 번에 하나의 완전한 링을 선택해 주세요." title:U_CDA_TITLE
                undefined
            )
            else
            (
                for ringBits in ringSets do
                (
                    local data = UCDA_GetLoopData obj ringBits
                    if data != undefined do
                    (
                        totalDiameter += data[3] * 2.0
                        validCount += 1
                    )
                )

                if validCount == 0 then
                (
                    messageBox "유효한 닫힌 원통 링을 찾지 못했습니다." title:U_CDA_TITLE
                    undefined
                )
                else
                (
                    local diameterValue = totalDiameter / validCount
                    UCDA_SetStatus ("현재 지름: " + (units.formatValue diameterValue) + " / 링 " + (validCount as string) + "개")
                    diameterValue
                )
            )
        )
    )
)

fn UCDA_ApplyDiameter targetDiameter =
(
    local obj = UCDA_GetTarget()
    if obj == undefined then false
    else if targetDiameter <= 0.0 then
    (
        messageBox "목표 지름은 0보다 커야 합니다." title:U_CDA_TITLE
        false
    )
    else
    (
        local vertBits = UCDA_GetSelectedVertsSmart obj

        if vertBits.numberSet < 3 then
        (
            messageBox "지름을 변경할 원통 링 버텍스 또는 엣지를 선택하세요." title:U_CDA_TITLE
            false
        )
        else
        (
            local ringResult = UCDA_GetSelectedRingSets obj vertBits
            local ringSets = ringResult[1]
            local rejectedComponentCount = ringResult[2]

            if rejectedComponentCount > 0 then
            (
                messageBox "닫힌 원통 링이 아닌 선택이 포함되어 있어 적용을 중단했습니다.\n한 번에 하나의 완전한 링을 선택해 주세요." title:U_CDA_TITLE
                UCDA_SetStatus "중단: 유효하지 않은 링 선택"
                false
            )
            else if ringSets.count == 0 then
            (
                messageBox "유효한 닫힌 원통 링을 찾지 못했습니다." title:U_CDA_TITLE
                UCDA_SetStatus "중단: 닫힌 링 없음"
                false
            )
            else
            (
                local targetRadius = targetDiameter * 0.5
                local plannedBits = #{}
                local plans = #()
                local plannedLoopCount = 0
                local preparationOk = true

                for ringBits in ringSets while preparationOk do
                (
                    local data = UCDA_GetLoopData obj ringBits

                    if data == undefined then
                    (
                        preparationOk = false
                    )
                    else
                    (
                        local center = data[1]
                        local axis = data[2]
                        local loopPlanCount = 0

                        for v in ringBits while preparationOk do
                        (
                            if not plannedBits[v] do
                            (
                                local p = [0,0,0]
                                local delta = [0,0,0]
                                local axial = [0,0,0]
                                local radial = [0,0,0]
                                local getOk = true

                                try(p = polyOp.getVert obj v)catch(getOk = false)

                                if not getOk then
                                (
                                    preparationOk = false
                                )
                                else
                                (
                                    delta = p - center
                                    axial = axis * (dot delta axis)
                                    radial = delta - axial

                                    if (length radial) <= 0.000001 then
                                    (
                                        preparationOk = false
                                    )
                                    else
                                    (
                                        append plans #(v, p, (center + axial + ((normalize radial) * targetRadius)))
                                        plannedBits[v] = true
                                        loopPlanCount += 1
                                    )
                                )
                            )
                        )

                        if loopPlanCount > 0 then plannedLoopCount += 1 else preparationOk = false
                    )
                )

                if not preparationOk or plans.count == 0 then
                (
                    messageBox "버텍스 위치를 안전하게 계산하지 못해 적용을 중단했습니다.\n오브젝트와 링 선택을 확인해 주세요." title:U_CDA_TITLE
                    UCDA_SetStatus "중단: 적용 위치 계산 실패"
                    false
                )
                else
                (
                    local applyOk = true
                    local restoreOk = true

                    undo "원통 지름 변경" on
                    (
                        for plan in plans while applyOk do
                        (
                            try(polyOp.setVert obj plan[1] plan[3])catch(applyOk = false)
                        )

                        if not applyOk do
                        (
                            for plan in plans do
                            (
                                try(polyOp.setVert obj plan[1] plan[2])catch(restoreOk = false)
                            )
                        )

                        if applyOk do
                        (
                            try(polyOp.setVertSelection obj plannedBits)catch()
                            UCDA_SetSubObject obj 1
                        )

                        try(update obj)catch()
                        try(redrawViews())catch()
                    )

                    if applyOk then
                    (
                        UCDA_SetStatus ("적용 완료: 링 " + (plannedLoopCount as string) + "개 / 버텍스 " + (plans.count as string) + "개")
                        true
                    )
                    else
                    (
                        if restoreOk then
                        (
                            messageBox "버텍스 적용에 실패해 원래 위치로 복원했습니다." title:U_CDA_TITLE
                            UCDA_SetStatus "실패: 원래 위치로 복원됨"
                        )
                        else
                        (
                            messageBox "버텍스 적용과 자동 복원에 실패했습니다.\n즉시 Undo하고 결과를 확인해 주세요." title:U_CDA_TITLE
                            UCDA_SetStatus "경고: 적용/복원 실패"
                        )
                        false
                    )
                )
            )
        )
    )
)

rollout U_CDA_Roll "원통 지름 변경 v0.2.0-beta" width:310 height:120
(
    spinner spnDiameter "목표 지름:" pos:[12,14] width:286 height:16 range:[0,1000000,1.0] type:#float scale:0.1
    button btnMeasure "현재 측정" pos:[12,42] width:138 height:30
    button btnApply "링 일괄 적용" pos:[160,42] width:138 height:30
    label lblStatus "대기" pos:[12,84] width:286 height:28

    on btnMeasure pressed do
    (
        local measuredValue = UCDA_MeasureDiameter()
        if measuredValue != undefined do spnDiameter.value = measuredValue
    )

    on btnApply pressed do UCDA_ApplyDiameter spnDiameter.value
    on U_CDA_Roll open do lblStatus.text = U_CDA_LastStatus
)

createDialog U_CDA_Roll style:#(#style_titlebar, #style_sysmenu, #style_toolwindow)
