// Test of src/Hardware.script.js:
//   node test/Hardware.script.test.js                 with the test data below
//   node test/Hardware.script.test.js <OAM>.debug.xml with script and data of an application, OpenKNXproducer creates this file with --Debug
// The device is simulated, so this does not replace a test in ETS
const fs = require('fs'), path = require('path'), vm = require('vm');

// same data as inserted by the OpenKNXproducer. Colors are numbers in ETS, :n is the n-th ParameterRef of a parameter
const cTestData = `
var BASE_hwDefaults = {"BASE_ModuleEnabled_SWA":1,"BASE_ModuleEnabled_PWR":1,"SWA_VisibleChannels":4,"BI_VisibleChannels":4,"MOD_Text":"Standard","MOD_Color":-65536,"MOD_Float":1.5,"MOD_TwoRefs:2":3,"MOD_ManyRefs:12":5,"BLE_VisibleChannels":10};
var BASE_hwDevices = {
"0":{"no":0,"info":"","name":"Alles","state":0,"values":{}},
"9472":{"no":9472,"info":"","name":"Shelly Plus 1","state":1499286368,"values":{"BASE_ModuleEnabled_PWR":0,"SWA_VisibleChannels":1,"BI_VisibleChannels":1,"MOD_Text":"Relais \\"1\\" & <ä>","MOD_Color":-16711936,"MOD_Float":0.25,"MOD_TwoRefs:2":7,"MOD_ManyRefs:12":6}},
"9488":{"no":9488,"info":"","name":"Shelly 2PM Gen3","state":1029441735,"values":{"SWA_VisibleChannels":2,"BI_VisibleChannels":2,"MOD_Text":"","MOD_Float":-3,"MOD_TwoRefs:2":8}},
"9495":{"no":9495,"info":"","name":"Shelly i4 Gen3","state":328827569,"values":{"BASE_ModuleEnabled_SWA":0,"BASE_ModuleEnabled_PWR":0,"SWA_VisibleChannels":1,"MOD_Color":-1}}
};
`;
const cAbort = 'Eine Ausnahme vom Typ "Knx.Ets.DynamicData.AbortActivityCalculationException" wurde ausgelöst.';
const cSelect = 'BASE_HwDevice', cState = 'BASE_HwAppliedState', cDevice = 'BASE_HwAppliedDevice', cResult = 'BASE_HwResult';

let sFails = 0;
function check(iName, iOk) {
    if (!iOk) sFails++;
    console.log((iOk ? 'ok     ' : 'FEHLER ') + iName);
}

function finish() {
    console.log(sFails ? sFails + ' Fehler' : 'alles ok');
    process.exit(sFails ? 1 : 0);
}

function load(iSource) {
    const lContext = { sLog: [], Log: { error(iText) { lContext.sLog.push(iText); } } };
    vm.createContext(lContext);
    vm.runInContext(iSource, lContext);
    return lContext;
}

// Device with the defaults of all parameters. iFirstRef is the ParameterRef which getParameterByName returns
function createDevice(iScript, iFirstRef = 1) {
    const lValues = {}, lLog = [], lNames = [];
    let lFailure = null;
    const add = (iName, iValue) => {
        const [lName, lRef] = iName.split(':');
        if (!lNames.includes(lName)) lNames.push(lName);
        lValues[lName + ':' + (lRef || 1)] = iValue;
        // the other ParameterRefs exist, too, but nobody may write them
        if (lRef) for (const lOther of [1, 3]) lValues[lName + ':' + lOther] = 99;
    };
    for (const lName in iScript.BASE_hwDefaults) add(lName, iScript.BASE_hwDefaults[lName]);
    for (const lName of [cSelect, cState, cDevice]) add(lName, 0);
    add(cResult, '-');
    const parameter = (iIndex, iRef) => {
        const lKey = lNames[iIndex] + ':' + iRef;
        if (!(lKey in lValues)) return null;
        return {
            parameterRefId: `M-00FA_A-0001_P-${iIndex}_R-${iIndex}${String(iRef).padStart(2, '0')}`,
            get value() { return lValues[lKey]; },
            set value(iValue) {
                if (lFailure && lFailure.key === lKey) {
                    const lMessage = lFailure.message;
                    if (!lFailure.always) lFailure = null;
                    throw new Error(lMessage);
                }
                if (typeof iValue !== typeof lValues[lKey]) throw new Error(`${lKey}: falscher Typ ${typeof iValue}`);
                lLog.push(lKey);
                lValues[lKey] = iValue;
            }
        };
    };
    return {
        values: lValues,
        log: lLog,
        fail(iName, iMessage, iAlways) { lFailure = { key: key(iName), message: iMessage, always: iAlways }; },
        getParameterByName(iName) {
            const lIndex = lNames.indexOf(iName);
            return lIndex < 0 ? null : parameter(lIndex, lValues[iName + ':' + iFirstRef] === undefined ? 1 : iFirstRef);
        },
        getParameterById(iId) {
            const [, lIndex, lRef] = /_P-(\d+)_R-\1(\d\d)$/.exec(iId);
            return parameter(Number(lIndex), Number(lRef));
        }
    };
}

function key(iName) { return iName.includes(':') ? iName : iName + ':1'; }

// All tests which work with any data
function testData(iScript, iProgress) {
    const lNames = Object.keys(iScript.BASE_hwDefaults), lDevices = iScript.BASE_hwDevices, lKeys = Object.keys(lDevices).map(Number);
    const lSuffix = iProgress ? ' (mit progress)' : '';
    const run = (iDevice, iKey) => {
        iDevice.values[key(cSelect)] = iKey;
        iDevice.log.length = 0;
        iScript.BASE_hwApply(iDevice, undefined, iProgress);
    };
    const expected = (iKey, iName) => iName in lDevices[iKey].values ? lDevices[iKey].values[iName] : iScript.BASE_hwDefaults[iName];
    // everything but the result
    const snapshot = iDevice => JSON.stringify({ ...iDevice.values, [key(cResult)]: 0 });

    for (const lFrom of lKeys) for (const lTo of lKeys) {
        const lDevice = createDevice(iScript);
        const lUntouched = Object.keys(lDevice.values).filter(lKey => lDevice.values[lKey] === 99);
        run(lDevice, lFrom);
        run(lDevice, lTo);
        const lChanges = lNames.filter(lName => expected(lFrom, lName) !== expected(lTo, lName));
        check(`${lDevices[lFrom].name} -> ${lDevices[lTo].name}${lSuffix}`,
            lNames.every(lName => lDevice.values[key(lName)] === expected(lTo, lName))
            && lUntouched.every(lKey => lDevice.values[lKey] === 99)
            && lChanges.every(lName => lDevice.log.includes(key(lName)))
            && new Set(lDevice.log).size === lDevice.log.length
            && lNames.filter(lName => lDevice.log.includes(key(lName))).length === lChanges.length
            && lDevice.values[key(cSelect)] === lTo
            && lDevice.values[key(cState)] === lDevices[lTo].state
            && lDevice.values[key(cDevice)] === lTo
            && lDevice.values[key(cResult)] === `${lDevices[lTo].name} übernommen, ${lChanges.length} Werte geändert.`);
    }

    // abort at the first, a middle and the last write access, we use the two devices with the most differences
    const differences = (iFrom, iTo) => lNames.filter(lName => expected(iFrom, lName) !== expected(iTo, lName));
    const [lOld, lNew] = lKeys.flatMap(lFrom => lKeys.map(lTo => [lFrom, lTo])).reduce((iBest, iPair) => differences(...iPair).length > differences(...iBest).length ? iPair : iBest);
    const lChanged = differences(lOld, lNew);
    if (!lChanged.length) {
        console.log('alle Geräte haben dieselben Werte, Abbruch nicht getestet' + lSuffix);
        return;
    }
    for (const lName of [lChanged[0], lChanged[lChanged.length >> 1], cDevice])
        for (const [lMessage, lResult] of [[cAbort, 'Abgebrochen, es wurde nichts geändert.'], ['kaputt', 'Fehler, alte Werte und Auswahl wiederhergestellt. Grund: kaputt']]) {
            const lDevice = createDevice(iScript);
            run(lDevice, lOld);
            const lBefore = snapshot(lDevice);
            lDevice.fail(lName, lMessage);
            run(lDevice, lNew);
            check(`Abbruch bei ${lName}: ${lResult}${lSuffix}`, snapshot(lDevice) === lBefore && lDevice.values[key(cResult)] === lResult);
        }
}

// Tests which need the test data of this file
function testDetails(iScript) {
    // each value of its own, so the special types are not hidden by an earlier abort
    for (const lName of ['MOD_Text', 'MOD_Color', 'MOD_Float', 'MOD_TwoRefs:2', 'MOD_ManyRefs:12']) {
        for (const lFirstRef of [1, 2]) {
            const lDevice = createDevice(iScript, lFirstRef);
            const apply = iKey => { lDevice.values[key(cSelect)] = iKey; iScript.BASE_hwApply(lDevice); };
            apply(9472);
            const lSet = lDevice.values[key(lName)] === iScript.BASE_hwDevices[9472].values[lName];
            lDevice.fail(cDevice, 'kaputt');
            apply(0);
            check(`${lName}: gesetzt und nach Abbruch wiederhergestellt, ParameterRef ${lFirstRef} aktiv`,
                lSet && lDevice.values[key(lName)] === iScript.BASE_hwDevices[9472].values[lName]);
        }
    }

    // ETS decides whether a value is a number or a text
    let lDevice = createDevice(iScript);
    lDevice.values['SWA_VisibleChannels:1'] = '4';
    lDevice.values['MOD_Text:1'] = 5;
    lDevice.values['BLE_VisibleChannels:1'] = '10';
    lDevice.values[key(cSelect)] = 9488;
    iScript.BASE_hwDevices[9488].values.MOD_Text = '12';
    iScript.BASE_hwApply(lDevice);
    check('alter Wert Text: schreibt Text', lDevice.values['SWA_VisibleChannels:1'] === '2');
    check('alter Wert Zahl: schreibt Zahl', lDevice.values['MOD_Text:1'] === 12);
    check('gleicher Wert als Text: wird nicht geschrieben', !lDevice.log.includes('BLE_VisibleChannels:1'));

    // missing parameters
    for (const [lMissing, lReason] of [['BI_VisibleChannels:1', 'BI_VisibleChannels'], ['MOD_TwoRefs:2', 'MOD_TwoRefs:2']]) {
        lDevice = createDevice(iScript);
        lDevice.values[key(cSelect)] = 9472;
        delete lDevice.values[lMissing];
        iScript.BASE_hwApply(lDevice);
        check(`${lReason} fehlt: wird gemeldet`, lDevice.values[key(cSelect)] === 0 && lDevice.values['SWA_VisibleChannels:1'] === 4
            && lDevice.values[key(cResult)] === `Fehler, alte Werte und Auswahl wiederhergestellt. Grund: Parameter ${lReason} fehlt`);
    }

    // the update of the application removed the device whose values are applied, so the dropdown has no entry for it
    lDevice = createDevice(iScript);
    lDevice.values[key(cDevice)] = 4711;
    lDevice.values[key(cSelect)] = 9472;
    lDevice.fail('BI_VisibleChannels', cAbort);
    iScript.BASE_hwApply(lDevice);
    check('Abbruch, übernommenes Gerät gibt es nicht mehr: Auswahl ist "Alles"', lDevice.values[key(cSelect)] === 0
        && lDevice.values[key(cDevice)] === 4711 && lDevice.values[key(cResult)] === 'Abgebrochen, es wurde nichts geändert.');

    // text for a number
    lDevice = createDevice(iScript);
    lDevice.values[key(cSelect)] = 9495;
    iScript.BASE_hwDevices[9495].values.BI_VisibleChannels = 'vier';
    iScript.BASE_hwApply(lDevice);
    check('Text für eine Zahl: Fehler nennt den Parameter, nichts geändert', lDevice.values[key(cSelect)] === 0 && lDevice.values['SWA_VisibleChannels:1'] === 4
        && lDevice.values['BI_VisibleChannels:1'] === 4 && lDevice.values[key(cState)] === 0
        && lDevice.values[key(cResult)] === "Fehler, alte Werte und Auswahl wiederhergestellt. Grund: Parameter BI_VisibleChannels: vier ist keine Zahl");

    // errors which are passed on to ETS
    const throws = iAction => { try { iAction(); return ''; } catch (e) { return e.message; } };
    lDevice = createDevice(iScript);
    lDevice.values[key(cSelect)] = 4711;
    check('unbekanntes Gerät: Fehler geht an die ETS', /4711/.test(throws(() => iScript.BASE_hwApply(lDevice))) && lDevice.log.length === 0);
    lDevice.values[key(cSelect)] = 9472;
    lDevice.fail('BI_VisibleChannels', 'gesperrt', true);
    check('Zurückschreiben scheitert: Fehler geht an die ETS', throws(() => iScript.BASE_hwApply(lDevice)) === 'gesperrt');

    // long messages have to fit into the parameter
    lDevice = createDevice(iScript);
    lDevice.values[key(cSelect)] = 9472;
    lDevice.fail('BI_VisibleChannels', 'x'.repeat(500));
    iScript.BASE_hwApply(lDevice);
    check('langer Fehlertext: gekürzt auf 200 Zeichen', lDevice.values[key(cResult)].length === 200);

    // progress
    const lProgress = [];
    lDevice = createDevice(iScript);
    lDevice.values[key(cSelect)] = 9472;
    iScript.BASE_hwApply(lDevice, undefined, { setText(iText) { lProgress.push(iText); }, setProgress(iPercent) { lProgress.push(iPercent); } });
    check('progress: endet mit 100 %', lProgress[lProgress.length - 1] === 100 && lProgress.includes('Hardware: Shelly Plus 1 übernommen.'));
}

// Button "Vom Gerät lesen" with a simulated connection to the device
function testRead(iSource) {
    const cDropdownBefore = 9495, cApplied = 9472, cWifi = 1992818688 + 9488;
    const cInvalid = 'Keine gültige Antwort vom Gerät. Ist es verbunden und die Firmware aktuell?';
    const cNoNumber = 'Die Firmware nennt keine Gerätenummer. Es wurde nichts geändert.';
    const cAborted = 'Abgebrochen, es wurde nichts geändert.';

    // iAnswer is returned by the device, an Error is thrown instead
    const read = (iAnswer, iOptions = {}) => {
        const lScript = load(iSource);
        lScript.BASE_hwDevices[cWifi] = { no: 9488, info: 'WIFI', name: 'Shelly 2PM Gen3 WIFI', state: 4711, values: { SWA_VisibleChannels: 3 } };
        const lDevice = createDevice(lScript);
        lDevice.values[key(cSelect)] = cApplied;
        lScript.BASE_hwApply(lDevice);
        lDevice.values[key(cSelect)] = cDropdownBefore;
        lDevice.log.length = 0;
        if (iOptions.undo) lDevice.withUndo = (iTitle, iFunction) => iOptions.undo(iFunction, lDevice, iTitle);
        if (iOptions.fail) lDevice.fail(iOptions.fail, iOptions.message || cAbort, iOptions.always);
        const lCalls = [], lProgress = [];
        const call = iName => {
            lDevice.log.push(iName);
            if (iOptions[iName]) throw new Error(iOptions[iName]);
        };
        const lOnline = {
            connect() { call('connect'); },
            invokeFunctionProperty(...iArguments) {
                lCalls.push(JSON.stringify(iArguments));
                call('invoke');
                if (iAnswer instanceof Error) throw iAnswer;
                return iAnswer;
            },
            disconnect() { call('disconnect'); }
        };
        const lBefore = { ...lDevice.values };
        let lThrown = '';
        try {
            lScript.BASE_hwRead(lDevice, lOnline,
                iOptions.noProgress ? undefined : { setText(iText) { lProgress.push(iText); }, setProgress(iPercent) { lProgress.push(iPercent); } });
        } catch (e) { lThrown = e.message; }
        return {
            script: lScript, device: lDevice, calls: lCalls, progress: lProgress, thrown: lThrown,
            dropdown: lDevice.values[key(cSelect)], result: lDevice.values[key(cResult)],
            changed: Object.keys(lBefore).filter(lKey => lBefore[lKey] !== lDevice.values[lKey])
        };
    };
    const percent = iRun => iRun.progress.filter(iEntry => typeof iEntry === 'number').pop();
    // connect, one question, disconnect before the first parameter is written
    const connection = iRun => {
        const lLog = iRun.device.log;
        return lLog.slice(0, 3).join() === 'connect,invoke,disconnect' && lLog.filter(iEntry => iEntry === 'disconnect').length === 1
            && iRun.calls.join() === '[158,4,[0]]';
    };

    const success = (iTitle, iRun, iKey) => {
        const lScript = iRun.script, lHardware = lScript.BASE_hwDevices[iKey], lOld = lScript.BASE_hwDevices[cApplied];
        const lValue = (iDevice, iName) => iName in iDevice.values ? iDevice.values[iName] : lScript.BASE_hwDefaults[iName];
        const lNames = Object.keys(lScript.BASE_hwDefaults);
        const lCount = lNames.filter(lName => lValue(lOld, lName) !== lValue(lHardware, lName)).length;
        check(`Lesen, ${iTitle}: gelesen und übernommen`, !iRun.thrown && iRun.dropdown === iKey && connection(iRun)
            && iRun.result === `${lHardware.name} gelesen und übernommen, ${lCount} Werte geändert.`
            && lNames.every(lName => iRun.device.values[key(lName)] === lValue(lHardware, lName))
            && iRun.device.values[key(cState)] === lHardware.state && iRun.device.values[key(cDevice)] === iKey
            && percent(iRun) === 100 && iRun.progress.includes(`Hardware: ${lHardware.name} gelesen und übernommen.`));
    };
    success('2PM Gen3', read([0, 1, 0x25, 0x10, 0, 0]), 9488);
    success('neuere Formatversion', read([0, 1, 0x25, 0x10, 0, 0, 99]), 9488);
    success('Variante WIFI', read([0, 1, 0x25, 0x10, 0x76, 0xC8]), cWifi);
    success('.NET-Byte-Array ohne Methoden', read({ length: 6, 0: 0, 1: 1, 2: 0x25, 3: 0x10, 4: 0, 5: 0 }), 9488);
    success('disconnect wirft', read([0, 1, 0x25, 0x10, 0, 0], { disconnect: 'getrennt' }), 9488);
    const lSilent = read([0, 1, 0x25, 0x10, 0, 0], { noProgress: true });
    check('Lesen ohne progress', !lSilent.thrown && lSilent.dropdown === 9488);

    // nothing but the result changes
    const failure = (iTitle, iRun, iResult, iConnection = connection) => {
        check(`Lesen, ${iTitle}: ${iResult}`, !iRun.thrown && iRun.dropdown === cDropdownBefore && iRun.result === iResult
            && iRun.changed.join() === key(cResult) && iConnection(iRun) && percent(iRun) === 100);
    };
    failure('unbekanntes Gerät', read([0, 1, 0x25, 0x11, 0, 0]), 'Das Gerät mit der Nummer 0x2511 steht nicht in der Liste. Es wurde nichts geändert.');
    failure('Nummer mit führender Null', read([0, 1, 0x00, 0xAB, 0, 0]), 'Das Gerät mit der Nummer 0x00AB steht nicht in der Liste. Es wurde nichts geändert.');
    failure('unbekannte Variante', read([0, 1, 0x25, 0x10, 0x12, 0x34]), 'Von Gerät 0x2510 steht diese Firmware-Variante nicht in der Liste. Es wurde nichts geändert.');
    failure('ohne DEVICE_NO', read([1]), cNoNumber);
    for (const [lTitle, lAnswer] of [['null', null], ['undefined', undefined], ['leer', []], ['zu kurz', [0, 1, 0x25]], ['5 Byte', [0, 1, 0x25, 0x10, 0]],
        ['DEVICE_NO 0', [0, 1, 0, 0, 0, 0]], ['DEVICE_NO 0 mit Prüfzahl', [0, 1, 0, 0, 0x76, 0xC8]]])
        failure(lTitle, read(lAnswer), cInvalid);
    failure('Exception', read(new Error('Timeout')), `${cInvalid} Grund: Timeout`);
    failure('Exception und disconnect wirft', read(new Error('Timeout'), { disconnect: 'getrennt' }), `${cInvalid} Grund: Timeout`);
    failure('connect wirft', read([0, 1, 0x25, 0x10, 0, 0], { connect: 'nicht erreichbar' }), `${cInvalid} Grund: nicht erreichbar`,
        iRun => iRun.device.log.join() === `connect,${key(cResult)}` && !iRun.calls.length);
    const lLong = read(new Error('x'.repeat(500)));
    check('Lesen, langer Fehlertext: gekürzt auf 200 Zeichen', !lLong.thrown && lLong.result.length === 200);

    // the user answers "no" to the question of ETS about group addresses, at a value and at the dropdown
    for (const lName of ['SWA_VisibleChannels', cSelect, cDevice]) {
        const lRun = read([0, 1, 0x25, 0x10, 0, 0], { fail: lName });
        check(`Lesen, Abbruch bei ${lName}: ${cAborted}`, !lRun.thrown && lRun.dropdown === cDropdownBefore && lRun.result === cAborted
            && lRun.changed.join() === key(cResult) && connection(lRun) && percent(lRun) === 100);
    }

    // withUndo (since ETS 6.1.1), all parameters are written during the transaction
    let lUndone = 0;
    const cUndo = (iFunction, iDevice, iTitle) => {
        const lCount = iDevice.log.length;
        iFunction();
        if (lCount === 3 && typeof iTitle === 'string' && iTitle) lUndone++;
    };
    success('mit withUndo', read([0, 1, 0x25, 0x10, 0, 0], { undo: cUndo }), 9488);
    check('Lesen, withUndo wird einmal aufgerufen, nach dem Trennen und vor dem ersten Schreiben', lUndone === 1);
    // the answer "no" arrives at a value or at the end of the transaction, then ETS has already reverted it
    const revert = iMessage => (iFunction, iDevice) => {
        const lValues = { ...iDevice.values };
        iFunction();
        Object.assign(iDevice.values, lValues);
        throw new Error(iMessage);
    };
    for (const [lTitle, lOptions] of [['bei einem Wert', { undo: cUndo, fail: 'SWA_VisibleChannels' }], ['am Ende', { undo: revert(cAbort) }]]) {
        const lRun = read([0, 1, 0x25, 0x10, 0, 0], lOptions);
        check(`Lesen, withUndo, "Nein" ${lTitle}: ${cAborted}`, !lRun.thrown && lRun.dropdown === cDropdownBefore && lRun.result === cAborted
            && lRun.changed.join() === key(cResult) && connection(lRun) && percent(lRun) === 100 && !lRun.script.sLog.length);
    }

    // without withUndo ETS6 does not ask during an online action, unlinking the group addresses fails. Then just the dropdown changes,
    // so the page shows its hint, and the other button takes over the values, there ETS is able to ask
    const cUnlink = "The operation 'Unlink '13.0.39 Shelly: 37: Temperatur' ...";
    const cPending = 'Shelly 2PM Gen3 erkannt. Bitte noch „Werte aus gewählter Hardware übernehmen“ drücken, '
        + 'nur dort kann die ETS nach verknüpften Gruppenadressen fragen.';
    const lEnd = read([0, 1, 0x25, 0x10, 0, 0], { undo: revert(cUnlink) });
    check('Lesen, withUndo, Fehler am Ende: Gerät gewählt, nichts übernommen', !lEnd.thrown && lEnd.dropdown === 9488 && lEnd.result === cPending
        && lEnd.changed.sort().join() === [key(cSelect), key(cResult)].sort().join());
    for (const lName of ['SWA_VisibleChannels', cSelect, cDevice]) {
        const lRun = read([0, 1, 0x25, 0x10, 0, 0], { fail: lName, message: cUnlink });
        check(`Lesen, Fehler bei ${lName}: Gerät gewählt, nichts übernommen`, !lRun.thrown && lRun.script.sLog.join() === 'Hardware: ' + cUnlink && lRun.dropdown === 9488 && lRun.result === cPending
            && lRun.changed.sort().join() === [key(cSelect), key(cResult)].sort().join() && connection(lRun) && percent(lRun) === 100);
        lRun.script.BASE_hwApply(lRun.device);
        check(`Lesen, Fehler bei ${lName}, danach Übernehmen`, lRun.device.values['SWA_VisibleChannels:1'] === 2 && lRun.device.values[key(cDevice)] === 9488
            && lRun.device.values[key(cState)] === 1029441735 && /^Shelly 2PM Gen3 übernommen, \d+ Werte geändert\.$/.test(lRun.device.values[key(cResult)]));
    }
    // the user answers "no" there: back to the device whose values are applied
    const lNo = read([0, 1, 0x25, 0x10, 0, 0], { fail: 'SWA_VisibleChannels', message: cUnlink });
    lNo.device.fail('SWA_VisibleChannels', cAbort);
    lNo.script.BASE_hwApply(lNo.device);
    check('Lesen mit Fehler, danach Übernehmen mit "Nein"', lNo.device.values[key(cSelect)] === cApplied && lNo.device.values[key(cDevice)] === cApplied
        && lNo.device.values['SWA_VisibleChannels:1'] === 1 && lNo.device.values[key(cResult)] === cAborted);
    const lLocked = read([0, 1, 0x25, 0x10, 0, 0], { fail: 'SWA_VisibleChannels', message: 'gesperrt', always: true });
    check('Lesen, Zurückschreiben scheitert: Fehler geht an die ETS', lLocked.thrown === 'gesperrt');
    const lLockedUndo = read([0, 1, 0x25, 0x10, 0, 0], { undo: cUndo, fail: 'SWA_VisibleChannels', message: 'gesperrt', always: true });
    check('Lesen, withUndo, Zurückschreiben scheitert: Fehler geht an die ETS', lLockedUndo.thrown === 'gesperrt');
}

// ParameterCalculation of the url
function testUrl(iScript) {
    for (const lUrl of ['https://device.openknx.de/X', 'geändert', '', undefined]) {
        const lOutput = { Output: lUrl };
        iScript.BASE_hwKeepUrl({ Url: lUrl }, lOutput, { Url: 'https://device.openknx.de/X' });
        check(`URL "${lUrl}" kommt zurück`, lOutput.Output === 'https://device.openknx.de/X');
    }
    let lWritten = false;
    iScript.BASE_hwKeepUrl({}, { get Output() { return 'U'; }, set Output(iValue) { lWritten = true; } }, { Url: 'U' });
    check('unveränderte URL wird nicht geschrieben', !lWritten);
    let lThrown = false;
    const lReadOnly = { get Output() { return 'x'; }, set Output(iValue) { throw new Error('gesperrt'); } };
    for (const [lOutput, lContext] of [[lReadOnly, { Url: 'U' }], [{ Output: 'x' }, undefined], [undefined, { Url: 'U' }]])
        try { iScript.BASE_hwKeepUrl({}, lOutput, lContext); } catch (e) { lThrown = true; }
    check('BASE_hwKeepUrl wirft nie', !lThrown);
}

// Texts and attributes are decoded, this is sufficient for the output of OpenKNXproducer
function decodeXml(iText) {
    const lNames = { lt: '<', gt: '>', quot: '"', apos: "'", amp: '&' };
    return iText.replace(/&(?:#x([0-9a-f]+)|#(\d+)|(\w+));/gi, (iAll, iHex, iNumber, iName) =>
        iName ? lNames[iName] : String.fromCodePoint(iHex ? parseInt(iHex, 16) : Number(iNumber)));
}

// Each url field of a device has to get back its url, if the user changes it
function testPageUrls(iXml, iScript) {
    const attribute = (iElement, iName) => decodeXml(new RegExp(` ${iName}="([^"]*)"`).exec(iElement)[1]);
    const lFields = [...iXml.matchAll(/<Parameter Id="[^"]*_P-0098(\d{3})"[^>]*>/g)];
    const lUsed = [...iXml.matchAll(/<ParameterRefRef RefId="[^"]*_P-0098(\d{3})_R-0098\1\d\d"(?![^>]*AliasName)[^>]*>/g)];
    const lCalculations = [...iXml.matchAll(/<ParameterCalculation Id="[^"]*_PC-0098(\d{3})"[\s\S]*?<\/ParameterCalculation>/g)];
    const numbers = iMatches => iMatches.map(iMatch => iMatch[1]).join();
    check(`URL: ${lFields.length} Felder, jedes hat eine Berechnung und wird einmal angezeigt`,
        numbers(lCalculations) === numbers(lFields) && numbers(lUsed) === numbers(lFields));
    lFields.forEach(([lField], lIndex) => {
        const [lCalculation, lNumber] = lCalculations[lIndex] || [''];
        const lUrl = attribute(lField, 'Value'), lOutput = { Output: 'geändert' };
        const lSides = [...lCalculation.matchAll(/<ParameterRefRef RefId="[^"]*_P-0098(\d{3})_R-\d+" AliasName="(\w+)"/g)].map(iMatch => iMatch[1] + iMatch[2]);
        // ETS passes the parameters as object, a wrong text is not valid JSON
        iScript[attribute(lCalculation, 'LRTransformationFunc')]({ Url: 'geändert' }, lOutput, JSON.parse(attribute(lCalculation, 'LRTransformationParameters')));
        check(`URL ${lUrl} kommt zurück`, lOutput.Output === lUrl && lSides.join() === `${lNumber}Url,${lNumber}Output`);
    });
}

// Dropdown and hint have to belong to the data of the script
function testPage(iXml, iScript) {
    const lDevices = iScript.BASE_hwDevices;
    const lType = /<ParameterType [^>]*Name="HwDevice">[\s\S]*?<\/ParameterType>/.exec(iXml)[0];
    const lEntries = [...lType.matchAll(/<Enumeration Text="([^"]*)" Value="(\d+)"/g)];
    check('Dropdown: Texte und Werte wie im Skript, "Alles" zuerst', lEntries.length === Object.keys(lDevices).length && lEntries[0][2] === '0'
        && lEntries.every(([, lText, lKey]) => lDevices[lKey] && decodeXml(lText) === lDevices[lKey].name));
    const lStates = [...iXml.matchAll(/<when test="(\d+)">\s*(?:<!--.*?-->\s*)?<choose ParamRefId="[^"]*_P-0099702_R-009970201">\s*<when test="!=(\d+)">/g)];
    check('Hinweis: je Eintrag einer mit dem HW-Stand des Skripts', lStates.length === lEntries.length
        && lStates.every(([, lKey, lState], lIndex) => lKey === lEntries[lIndex][2] && Number(lState) === lDevices[lKey].state));
    testPageUrls(iXml, iScript);
    // texts of a device may contain anything, but they never consist just of a placeholder
    check('keine Reste der Vorlagen', !/="%Hw\w+%"| (?!Text|Value|LRTransformationParameters)\w+="[^"]*%Hw|op:hardware\w+="/.test(iXml));
}

if (process.argv[2]) {
    const lXml = fs.readFileSync(process.argv[2], 'utf8');
    const lScript = /<Script>([\s\S]*?)<\/Script>/.exec(lXml);
    const lAll = lScript ? decodeXml(lScript[1]) : '';
    if (!lAll.includes('var BASE_hwDevices')) {
        console.log(`FEHLER ${process.argv[2]} enthält keine Hardware-Daten`);
        process.exit(1);
    }
    testPage(lXml, load(lAll));
    testData(load(lAll));
    testData(load(lAll), { setText() { }, setProgress() { } });
    testUrl(load(lAll));
    finish();
}

const lSource = fs.readFileSync(path.join(__dirname, '..', 'src', 'Hardware.script.js'), 'utf8');
check('nur ES3: kein let, const, => und JSON', !/\b(let|const|JSON)\b|=>/.test(lSource.replace(/\/\/.*/g, '')));
testData(load(cTestData + lSource));
testData(load(cTestData + lSource), { setText() { }, setProgress() { } });
testDetails(load(cTestData + lSource));
testRead(cTestData + lSource);
testUrl(load(cTestData + lSource));
finish();
