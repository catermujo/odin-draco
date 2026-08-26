package draco

import "core:c"

LINK :: #config(DRACO_LINK, "shared")

when ODIN_OS == .Linux {
    @(require) foreign import _cpp "system:stdc++"
} else when ODIN_OS == .Darwin {
    @(require) foreign import _cpp "system:c++"
}

when ODIN_OS == .Windows {
    when ODIN_ARCH == .amd64 {
        when LINK == "shared" {
            foreign import lib "windows_x64/draco_c.lib"
        } else when LINK == "static" {
            foreign import lib "windows_x64/draco_c_static.lib"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else when ODIN_ARCH == .arm64 {
        when LINK == "shared" {
            foreign import lib "windows_arm64/draco_c.lib"
        } else when LINK == "static" {
            foreign import lib "windows_arm64/draco_c_static.lib"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else {
        #panic("vendor/draco supports Windows amd64/arm64 only")
    }
} else when ODIN_OS == .Darwin {
    when ODIN_ARCH == .amd64 {
        when LINK == "shared" {
            foreign import lib "darwin_x64/libdraco_c.dylib"
        } else when LINK == "static" {
            foreign import lib "darwin_x64/draco_c.darwin.a"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else when ODIN_ARCH == .arm64 {
        when LINK == "shared" {
            foreign import lib "darwin_arm64/libdraco_c.dylib"
        } else when LINK == "static" {
            foreign import lib "darwin_arm64/draco_c.darwin.a"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else {
        #panic("vendor/draco supports Darwin amd64/arm64 only")
    }
} else when ODIN_OS == .Linux {
    when ODIN_ARCH == .amd64 {
        when LINK == "shared" {
            foreign import lib "linux_x64/libdraco_c.so"
        } else when LINK == "static" {
            foreign import lib "linux_x64/draco_c.linux.a"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else when ODIN_ARCH == .arm64 {
        when LINK == "shared" {
            foreign import lib "linux_arm64/libdraco_c.so"
        } else when LINK == "static" {
            foreign import lib "linux_arm64/draco_c.linux.a"
        } else {
            #panic("vendor/draco supports shared and static linking only")
        }
    } else {
        #panic("vendor/draco supports Linux amd64/arm64 only")
    }
} else {
    #panic("vendor/draco supports Windows, Darwin, and Linux only")
}

DataType :: enum c.int {
    DT_INVALID = 0,
    DT_INT8,
    DT_UINT8,
    DT_INT16,
    DT_UINT16,
    DT_INT32,
    DT_UINT32,
    DT_INT64,
    DT_UINT64,
    DT_FLOAT32,
    DT_FLOAT64,
    DT_BOOL,
    DT_TYPES_COUNT,
}

AttributeType :: enum c.int {
    INVALID = -1,
    POSITION = 0,
    NORMAL,
    COLOR,
    TEX_COORD,
    GENERIC,
    NAMED_ATTRIBUTES_COUNT,
}

DracoData :: struct {
    data_type: DataType,
    data:      rawptr,
}

DracoAttribute :: struct {
    attribute_type:    AttributeType,
    data_type:         DataType,
    num_components:    c.int,
    unique_id:         c.int,
    private_attribute: rawptr,
}

DracoMesh :: struct {
    num_faces:      c.int,
    num_vertices:   c.int,
    num_attributes: c.int,
    private_mesh:   rawptr,
}

DracoToUnityMesh :: struct {
    num_faces:    c.int,
    indices:      ^c.int,
    num_vertices: c.int,
    position:     ^f32,
    has_normal:   b8,
    normal:       ^f32,
    has_texcoord: b8,
    texcoord:     ^f32,
    has_color:    b8,
    color:        ^f32,
}

@(default_calling_convention = "c")
foreign lib {
    ReleaseDracoMesh :: proc(mesh_ptr: ^^DracoMesh) ---
    ReleaseDracoAttribute :: proc(attribute_ptr: ^^DracoAttribute) ---
    ReleaseDracoData :: proc(data_ptr: ^^DracoData) ---

    DecodeDracoMesh :: proc(data: [^]u8, length: c.uint, mesh: ^^DracoMesh) -> c.int ---
    GetAttribute :: proc(mesh: ^DracoMesh, index: c.int, attribute: ^^DracoAttribute) -> b8 ---
    GetAttributeByType :: proc(mesh: ^DracoMesh, attribute_type: AttributeType, index: c.int, attribute: ^^DracoAttribute) -> b8 ---
    GetAttributeByUniqueId :: proc(mesh: ^DracoMesh, unique_id: c.int, attribute: ^^DracoAttribute) -> b8 ---
    GetMeshIndices :: proc(mesh: ^DracoMesh, indices: ^^DracoData) -> b8 ---
    GetAttributeData :: proc(mesh: ^DracoMesh, attribute: ^DracoAttribute, data: ^^DracoData) -> b8 ---

    ReleaseUnityMesh :: proc(mesh_ptr: ^^DracoToUnityMesh) ---
    DecodeMeshForUnity :: proc(data: [^]u8, length: c.uint, mesh: ^^DracoToUnityMesh) -> c.int ---
}
