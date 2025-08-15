module veterinario::registro_mascotas {
    use std::string::{Self, String};
    use sui::clock::{Self, Clock};

    // --- Estructuras ---
    // Registro principal de una mascota
    public struct Mascota has key, store {
        id: UID,
        nombre: String,
        especie: String, // "Perro", "Gato", "Hamster"... etc
        raza: String,
        dueno: address,
        fecha_registro: u64,
        vacunas: vector<Vacuna>,
        consultas: vector<Consulta>,
        activa: bool,
    }

    // Registro de vacunas
    public struct Vacuna has copy, drop, store {
        nombre: String, // "Antirrabica" ... etc
        fecha: u64,
        veterinario: address,
        lote: String, // "LOT543"
    }

    // Registro de consultas
    public struct Consulta has copy, drop, store {
        motivo: String,
        diagnostico: String,
        tratamiento: String,
        fecha: u64,
        veterinario: address,
    }

    // NFT de logros/metas
    public struct InsigniaVeterinaria has key, store {
        id: UID,
        tipo_logro: String, // "Vacunacion completa", "Revision anual" ...etc
        descripcion: String,
        mascota_id: ID,
        fecha_obtencion: u64,
        emitida_por: address, // Veterinario que validó el logro
    }

    // --- Codigos de error ---
    const ERROR_NO_AUTORIZADO: u64 = 100;
    const ERROR_MASCOTA_INACTIVA: u64 = 101;
    const ERROR_ID_NO_EXISTE: u64 = 102;

    // --- Funciones ---

    // Crear una nueva mascota y registrarla
    public entry fun crear_mascota(nombre: vector<u8>, especie: vector<u8>, raza: vector<u8>, dueno: address, clock: &Clock, ctx: &mut TxContext) {
        let nueva_mascota = Mascota {
            id: object::new(ctx),
            nombre: string::utf8(nombre),
            especie: string::utf8(especie),
            raza: string::utf8(raza),
            dueno,
            fecha_registro: clock::timestamp_ms(clock),
            vacunas: vector::empty(),
            consultas: vector::empty(),
            activa: true,
        };
        transfer::public_transfer(nueva_mascota, dueno);
    }

    // Agregar vacuna al historial
    public entry fun agregar_vacuna(mascota: &mut Mascota, nombre_vacuna: vector<u8>, lote: vector<u8>, clock: &Clock, ctx: &mut TxContext) {
        let veterinario = tx_context::sender(ctx);
        assert!(mascota.activa, ERROR_MASCOTA_INACTIVA);

        let nueva_vacuna = Vacuna {
            nombre: string::utf8(nombre_vacuna),
            fecha: clock::timestamp_ms(clock),
            veterinario,
            lote: string::utf8(lote),
        };
        vector::push_back(&mut mascota.vacunas, nueva_vacuna);

        // Verificar si merece logro de "Vacunacion completa"
        verificar_logro_vacunacion(mascota, veterinario, clock, ctx);
    }

    // Agregar consulta
    public entry fun agregar_consulta(mascota: &mut Mascota, motivo: vector<u8>, diagnostico: vector<u8>, tratamiento: vector<u8>, clock: &Clock, ctx: &mut TxContext) {
        let veterinario = tx_context::sender(ctx);
        assert!(mascota.activa, ERROR_MASCOTA_INACTIVA);

        let nueva_consulta = Consulta {
            motivo: string::utf8(motivo),
            diagnostico: string::utf8(diagnostico),
            tratamiento: string::utf8(tratamiento),
            fecha: clock::timestamp_ms(clock),
            veterinario,
        };
        vector::push_back(&mut mascota.consultas, nueva_consulta);

        // Verificar logros basados en consultas
        verificar_logro_revision_anual(mascota,veterinario,clock, ctx);
    }

    // Transferir ownership de mascota a un nuevo dueño
    public entry fun transferir_mascota(mascota: Mascota, nuevo_dueno: address, ctx: &mut TxContext) {
        let dueno_actual = tx_context::sender(ctx);
        assert!(mascota.dueno == dueno_actual, ERROR_NO_AUTORIZADO);

        // Actualizar al dueño en el registro
        let mut mascota_actualizada = mascota;
        mascota_actualizada.dueno = nuevo_dueno;

        transfer::public_transfer(mascota_actualizada, nuevo_dueno);
        }

    // Desactivar mascota (en caso de fallecimiento)
    public entry fun desactivar_mascota(mascota: &mut Mascota, ctx: &mut TxContext) {
        let dueno_actual = tx_context::sender(ctx);
        assert!(mascota.dueno == dueno_actual, ERROR_NO_AUTORIZADO);
        // Marcar como inactiva a la mascota
        mascota.activa = false;
    }

    // Actualizar nombre de la mascota
    public entry fun actualizar_nombre_mascota(mascota: &mut Mascota, nuevo_nombre: vector<u8>, ctx: &mut TxContext) {
        let dueno_actual = tx_context::sender(ctx);
        assert!(mascota.dueno == dueno_actual, ERROR_NO_AUTORIZADO);
        mascota.nombre = string::utf8(nuevo_nombre);
    }

    // Actualizar raza de la mascota
    public entry fun actualizar_raza_mascota(mascota: &mut Mascota, nueva_raza: vector<u8>, ctx: &mut TxContext) {
        let dueno_actual = tx_context::sender(ctx);
        assert!(mascota.dueno == dueno_actual, ERROR_NO_AUTORIZADO);

        mascota.raza = string::utf8(nueva_raza);
    }

    // Eliminar una vacuna específica del historial (por indice)
    public entry fun eliminar_vacuna(mascota: &mut Mascota, indice_vacuna: u64, ctx: &mut TxContext) {
        let veterinario = tx_context::sender(ctx);
        assert!(mascota.activa, ERROR_MASCOTA_INACTIVA);
        assert!(indice_vacuna < vector::length(&mascota.vacunas), ERROR_ID_NO_EXISTE);
        
        vector::remove(&mut mascota.vacunas, indice_vacuna);
    }

    // --- Funciones de logros/metas ---
    
    // Verificar y emitir el logro de "Vacunacion completa" (3+ vacunas)
    fun verificar_logro_vacunacion( mascota: &Mascota, veterinario: address, clock: &Clock, ctx: &mut TxContext) {
        let total_vacunas = vector::length(&mascota.vacunas);
        if(total_vacunas >= 3) {
            let insignia = InsigniaVeterinaria {
                id: object::new(ctx),
                tipo_logro: string::utf8(b"Vacunacion completa"),
                descripcion: string::utf8(b"Mascota ha recibido 3 o más vacunas"),
                mascota_id: object::uid_to_inner(&mascota.id),
                fecha_obtencion: clock::timestamp_ms(clock),
                emitida_por: veterinario,
            };
            transfer::public_transfer(insignia, mascota.dueno);
        }
    }

    // Verificar logro de Revision Anual (3+ consultas)
    fun verificar_logro_revision_anual(mascota: &Mascota, veterinario: address, clock: &Clock, ctx: &mut TxContext) {
        let total_consultas = vector::length(&mascota.consultas);
        if (total_consultas >= 3) {
            let insignia = InsigniaVeterinaria {
                id: object::new(ctx),
                tipo_logro: string::utf8(b"Revision Anual completa"),
                descripcion: string::utf8(b"Mascota ha tenido 3 o más consultas anuales"),
                mascota_id: object::uid_to_inner(&mascota.id),
                fecha_obtencion: clock::timestamp_ms(clock),
                emitida_por: veterinario,
            };
            transfer::public_transfer(insignia, mascota.dueno);
        }
    }

    // --- Funciones de consulta ---

    // Obtener informacion basica de la mascota
    public fun obtener_info_mascota(mascota: &Mascota): (String, String, String, address, bool) {
        (mascota.nombre, mascota.especie, mascota.raza, mascota.dueno, mascota.activa)
    }

    // Contar total de vacunas
    public fun contar_vacunas(mascota: &Mascota): u64 {
        vector::length(&mascota.vacunas)
    }

    // Contar total de consultas
    public fun contar_consultas(mascota: &Mascota): u64 {
        vector::length(&mascota.consultas)
    }

}