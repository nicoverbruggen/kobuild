# Qt 5.2 converts -1 to each enum, which recent Clang rejects in constant expressions.
function(qt_traits source output)
    file(READ "${source}" traits)
    string(REPLACE "(T(0) < T(-1))" "std::is_unsigned<typename std::conditional<std::is_enum<T>::value, std::underlying_type<T>, std::common_type<T> >::type::type>::value" traits "${traits}")
    file(CONFIGURE OUTPUT "${output}" CONTENT "#include <type_traits>\n${traits}" @ONLY)
endfunction()
