with Interfaces.C;
with System;

package Itklib.Thin.Registration with SPARK_Mode => Off is
   procedure Translation_2D
     (Fixed, Moving : System.Address; Offset_X, Offset_Y : out Interfaces.C.double);
end Itklib.Thin.Registration;
